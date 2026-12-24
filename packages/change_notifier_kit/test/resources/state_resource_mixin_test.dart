// ignore_for_file: invalid_use_of_protected_member

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('StateResourcesMixin', () {
    group('resource ownership', () {
      testWidgets('disposes all owned resources when state is disposed', (
        tester,
      ) async {
        final GlobalKey<_TestState> key = GlobalKey<_TestState>();

        await tester.pumpWidget(_TestWidget(key: key));

        final _TestState state = key.currentState!;

        final StateField<String> stateField = state.stateField('initialState');

        final Mutation<void> mutation = state.mutation();

        final MutationGroup<void> group = state.mutationGroup();
        final Mutation<void> groupedMutation = group('item');

        final Debounce debounce = state.debounce(
          duration: const Duration(seconds: 1),
        );

        final Throttle throttle = state.throttle(
          duration: const Duration(seconds: 1),
          leading: false,
          trailing: true,
        );

        int debounceCalls = 0;
        int throttleCalls = 0;

        debounce.run(() => debounceCalls++);
        throttle.run(() => throttleCalls++);

        expect(stateField.state, 'initialState');
        expect(stateField.mounted, isTrue);

        stateField.state = 'updatedState';

        expect(stateField.state, 'updatedState');

        expect(debounce.isPending(), isTrue);
        expect(throttle.isTrailingPending(), isTrue);

        await tester.pumpWidget(const SizedBox());

        await tester.pump(const Duration(seconds: 2));

        expect(stateField.mounted, isFalse);

        expect(debounceCalls, 0);
        expect(throttleCalls, 0);

        expect(debounce.isPending(), isFalse);
        expect(throttle.isThrottled(), isFalse);
        expect(throttle.isTrailingPending(), isFalse);

        expect(mutation.isDisposed, isTrue);
        expect(groupedMutation.isDisposed, isTrue);

        await expectLater(
          mutation.run(() async {}),
          throwsA(isA<AssertionError>()),
        );

        await expectLater(
          groupedMutation.run(() async {}),
          throwsA(isA<AssertionError>()),
        );
      });

      testWidgets(
        'disposes initialized shared debounce and throttle with state',
        (tester) async {
          final GlobalKey<_TestState> key = GlobalKey<_TestState>();

          await tester.pumpWidget(_TestWidget(key: key));

          final _TestState state = key.currentState!;

          int debounceCalls = 0;
          int throttleCalls = 0;

          state.debounceRun(
            () => debounceCalls++,
            duration: const Duration(seconds: 1),
          );

          state.throttleRun(() => throttleCalls++);

          // Default throttle is leading, so this runs immediately.
          expect(throttleCalls, 1);

          await tester.pumpWidget(const SizedBox());

          await tester.pump(const Duration(seconds: 2));

          expect(debounceCalls, 0);
          expect(throttleCalls, 1);

          expect(() => state.debounceRun(() {}), throwsA(isA<StateError>()));

          expect(() => state.throttleRun(() {}), throwsA(isA<StateError>()));
        },
      );

      testWidgets('disposes all created state fields with the notifier', (
        tester,
      ) async {
        final GlobalKey<_TestState> key = GlobalKey<_TestState>();

        await tester.pumpWidget(_TestWidget(key: key));

        final _TestState state = key.currentState!;
        final StateField<String> firstField = state.stateField('first');
        final StateField<int> secondField = state.stateField(0);
        final StateField<bool> thirdField = state.stateField(false);

        expect(firstField.mounted, isTrue);
        expect(secondField.mounted, isTrue);
        expect(thirdField.mounted, isTrue);

        await tester.pumpWidget(const SizedBox());

        expect(firstField.mounted, isFalse);
        expect(secondField.mounted, isFalse);
        expect(thirdField.mounted, isFalse);
      });
    });

    group('dispose', () {
      testWidgets('disposes the resources before the rest of the state', (
        tester,
      ) async {
        final List<String> log = [];
        await tester.pumpWidget(_LoggingWidget(log));
        final _LoggingState state = tester.state(find.byType(_LoggingWidget));
        _Resource('first', log).disposeWith(state);
        _Resource('second', log).disposeWith(state);

        await tester.pumpWidget(const SizedBox());

        expect(log, ['second', 'first', 'state']);
      });

      testWidgets(
        'still finishes when a resource fails, and throws its error',
        (tester) async {
          final List<String> log = [];
          final StateError error = StateError('dispose failed');
          await tester.pumpWidget(_LoggingWidget(log));
          final _LoggingState state = tester.state(find.byType(_LoggingWidget));
          _Resource('first', log).disposeWith(state);
          _Resource('failing', log, error: error).disposeWith(state);

          await tester.pumpWidget(const SizedBox());

          expect(tester.takeException(), same(error));
          expect(log, ['failing', 'first', 'state']);
        },
      );
    });

    group('resource factories', () {
      testWidgets('reject resource creation after state disposal', (
        tester,
      ) async {
        final GlobalKey<_TestState> key = GlobalKey<_TestState>();

        await tester.pumpWidget(_TestWidget(key: key));

        final _TestState state = key.currentState!;

        await tester.pumpWidget(const SizedBox());

        expect(
          () => state.stateField('initialState'),
          throwsA(isA<StateError>()),
        );

        expect(() => state.mutation<void>(), throwsA(isA<StateError>()));

        expect(() => state.mutationGroup<void>(), throwsA(isA<StateError>()));

        expect(() => state.debounce(), throwsA(isA<StateError>()));

        expect(() => state.throttle(), throwsA(isA<StateError>()));
      });

      testWidgets(
        'reject shared rate resource initialization after state disposal',
        (tester) async {
          final GlobalKey<_TestState> key = GlobalKey<_TestState>();

          await tester.pumpWidget(_TestWidget(key: key));

          final _TestState state = key.currentState!;

          await tester.pumpWidget(const SizedBox());

          expect(() => state.debounceRun(() {}), throwsA(isA<StateError>()));

          expect(() => state.throttleRun(() {}), throwsA(isA<StateError>()));
        },
      );
    });

    group('shared rate resource forwarding', () {
      testWidgets('forwards debounce key and duration', (tester) async {
        final GlobalKey<_TestState> key = GlobalKey<_TestState>();

        await tester.pumpWidget(_TestWidget(key: key));

        final _TestState state = key.currentState!;

        int firstCalls = 0;
        int secondCalls = 0;

        state.debounceRun(
          () => firstCalls++,
          key: 'first',
          duration: const Duration(milliseconds: 100),
        );

        state.debounceRun(
          () => secondCalls++,
          key: 'second',
          duration: const Duration(milliseconds: 200),
        );

        await tester.pump(const Duration(milliseconds: 100));

        expect(firstCalls, 1);
        expect(secondCalls, 0);

        await tester.pump(const Duration(milliseconds: 100));

        expect(secondCalls, 1);

        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('forwards throttle keys', (tester) async {
        final GlobalKey<_TestState> key = GlobalKey<_TestState>();

        await tester.pumpWidget(_TestWidget(key: key));

        final _TestState state = key.currentState!;

        int firstCalls = 0;
        int secondCalls = 0;

        state.throttleRun(() => firstCalls++, key: 'first');

        state.throttleRun(() => secondCalls++, key: 'second');

        expect(firstCalls, 1);
        expect(secondCalls, 1);

        await tester.pumpWidget(const SizedBox());
      });
    });
  });
}

/// Records its disposal, and can fail.
class _Resource extends ChangeNotifier {
  _Resource(this.name, this.log, {this.error});

  final String name;
  final List<String> log;
  final Object? error;

  @override
  void dispose() {
    log.add(name);
    super.dispose();
    if (error case final Object error) throw error;
  }
}

class _LoggingWidget extends StatefulWidget {
  const _LoggingWidget(this.log);

  final List<String> log;

  @override
  State<_LoggingWidget> createState() => _LoggingState();
}

/// Records its own disposal, which the mixin's comes before.
abstract class _LoggingStateBase extends State<_LoggingWidget> {
  @override
  void dispose() {
    widget.log.add('state');
    super.dispose();
  }
}

class _LoggingState extends _LoggingStateBase
    with StateResourcesMixin<_LoggingWidget> {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

class _TestWidget extends StatefulWidget {
  const _TestWidget({super.key});

  @override
  State<_TestWidget> createState() => _TestState();
}

class _TestState extends State<_TestWidget>
    with StateResourcesMixin<_TestWidget> {
  @override
  Widget build(BuildContext context) {
    return const SizedBox();
  }
}
