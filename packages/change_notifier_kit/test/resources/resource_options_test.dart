// ignore_for_file: invalid_use_of_protected_member

import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The methods that both resource mixins provide.
abstract interface class _Resources {
  Mutation<T> mutation<T>({MutationConcurrency? concurrency});

  MutationGroup<T> mutationGroup<T>({
    Set<KeepAliveState> keepAliveStates,
    MutationConcurrency? concurrency,
  });

  FutureTask<T> futureTask<T>({
    required Future<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  });

  StreamTask<T> streamTask<T>({
    required Stream<T> Function() build,
    required AsyncState<T> Function() getState,
    required void Function(AsyncState<T> next) setState,
    void Function(Object error, StackTrace stackTrace)? onError,
    String? loadingMessage,
  });

  Debounce debounce({
    Duration duration,
    bool leading,
    bool? trailing,
    Duration? maxWait,
  });

  Throttle throttle({Duration duration, bool? leading, bool trailing});
}

class _Notifier extends ChangeNotifier
    with NotifierResourcesMixin
    implements _Resources {}

class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page>
    with StateResourcesMixin<_Page>
    implements _Resources {
  @override
  Widget build(BuildContext context) => const SizedBox();
}

Future<void> _withNotifier(
  WidgetTester tester,
  Future<void> Function(_Resources resources) run,
) async {
  final _Notifier notifier = _Notifier();
  await run(notifier);
  notifier.dispose();
}

Future<void> _withState(
  WidgetTester tester,
  Future<void> Function(_Resources resources) run,
) async {
  await tester.pumpWidget(const _Page());
  await run(tester.state<_PageState>(find.byType(_Page)));
  await tester.pumpWidget(const SizedBox());
}

void main() {
  group('NotifierResourcesMixin', () => _testOptions(_withNotifier));
  group('StateResourcesMixin', () => _testOptions(_withState));
}

void _testOptions(
  Future<void> Function(
    WidgetTester tester,
    Future<void> Function(_Resources resources) run,
  )
  withResources,
) {
  void testOptions(
    String description,
    Future<void> Function(WidgetTester tester, _Resources resources) body,
  ) {
    testWidgets(description, (tester) {
      return withResources(tester, (resources) => body(tester, resources));
    });
  }

  testOptions('mutation takes its own concurrency', (tester, resources) async {
    final Mutation<int> mutation = resources.mutation(
      concurrency: MutationConcurrency.ignoreIfBusy,
    );

    final Future<MutationResult<int>> first = mutation.run(() async => 1);
    final Future<MutationResult<int>> second = mutation.run(() async => 2);

    expect(await first, isA<MutationSucceeded<int>>());
    expect(await second, isA<MutationIgnored<int>>());
  });

  testOptions('mutationGroup takes its own options', (tester, resources) async {
    final MutationGroup<int> group = resources.mutationGroup(
      keepAliveStates: const {KeepAliveState.error},
      concurrency: MutationConcurrency.queue,
    );

    expect(group.keepAliveStates, {KeepAliveState.error});
    expect(group.concurrency, MutationConcurrency.queue);
  });

  testOptions('mutations use the configured concurrency by default', (
    tester,
    resources,
  ) async {
    ChangeNotifierKit.configure(
      mutationConcurrency: MutationConcurrency.ignoreIfBusy,
    );
    addTearDown(ChangeNotifierKit.resetForTesting);
    final MutationGroup<int> group = resources.mutationGroup();

    for (final Mutation<int> mutation in [
      resources.mutation(),
      group('item'),
    ]) {
      final Future<MutationResult<int>> first = mutation.run(() async => 1);
      final Future<MutationResult<int>> second = mutation.run(() async => 2);

      expect(await first, isA<MutationSucceeded<int>>());
      expect(await second, isA<MutationIgnored<int>>());
    }
    expect(group.keepAliveStates, isEmpty);
  });

  final StateError failure = StateError('offline');
  final Map<
    String,
    AsyncTask<int> Function(
      _Resources resources, {
      required AsyncState<int> Function() getState,
      required void Function(AsyncState<int> next) setState,
      required void Function(Object error, StackTrace stackTrace) onError,
    })
  >
  failingTasks = {
    'futureTask':
        (resources, {required getState, required setState, required onError}) =>
            resources.futureTask(
              build: () async => throw failure,
              getState: getState,
              setState: setState,
              onError: onError,
              loadingMessage: 'Loading',
            ),
    'streamTask':
        (resources, {required getState, required setState, required onError}) =>
            resources.streamTask(
              build: () => Stream.error(failure),
              getState: getState,
              setState: setState,
              onError: onError,
              loadingMessage: 'Loading',
            ),
  };

  for (final MapEntry(key: String name, value: create)
      in failingTasks.entries) {
    testOptions('$name takes its own options', (tester, resources) async {
      AsyncState<int> state = const AsyncInitial();
      final List<AsyncState<int>> published = [];
      final List<Object> errors = [];

      create(
        resources,
        getState: () => state,
        setState: (next) {
          state = next;
          published.add(next);
        },
        onError: (error, _) => errors.add(error),
      ).startBuild();
      await tester.pump();
      await tester.pump();

      expect(published.first, const AsyncLoading<int>('Loading'));
      expect(published.last, isA<AsyncError<int>>());
      expect(errors, [failure]);
    });
  }

  testOptions('debounce waits for 300 milliseconds by default', (
    tester,
    resources,
  ) async {
    int calls = 0;

    resources.debounce().run(() => calls++);
    await tester.pump(const Duration(milliseconds: 299));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, 1);
  });

  testOptions('debounce takes its own duration, leading, and trailing', (
    tester,
    resources,
  ) async {
    int calls = 0;
    int leadingCalls = 0;
    final Debounce both = resources.debounce(
      duration: const Duration(seconds: 1),
      leading: true,
      trailing: true,
    );
    final Debounce leadingOnly = resources.debounce(
      leading: true,
      trailing: false,
    );

    both
      ..run(() => calls++)
      ..run(() => calls++);
    leadingOnly
      ..run(() => leadingCalls++)
      ..run(() => leadingCalls++);
    expect(calls, 1);

    await tester.pump(const Duration(milliseconds: 999));
    expect(calls, 1);
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, 2);
    expect(leadingCalls, 1);
  });

  testOptions('debounce takes its own maxWait', (tester, resources) async {
    final Debounce debounce = resources.debounce(
      duration: const Duration(seconds: 2),
      maxWait: const Duration(seconds: 3),
    );
    int calls = 0;

    // The calls never stop for the whole duration.
    for (int second = 0; second < 3; second++) {
      debounce.run(() => calls++);
      expect(calls, 0);
      await tester.pump(const Duration(seconds: 1));
    }

    expect(calls, 1);
  });

  testOptions('throttle drops calls for 300 milliseconds by default', (
    tester,
    resources,
  ) async {
    final Throttle throttle = resources.throttle();
    int calls = 0;

    throttle.run(() => calls++);
    await tester.pump(const Duration(milliseconds: 299));
    throttle.run(() => calls++);
    expect(calls, 1);

    await tester.pump(const Duration(milliseconds: 1));
    throttle.run(() => calls++);
    expect(calls, 2);
  });

  testOptions('throttle runs both the first and the last call', (
    tester,
    resources,
  ) async {
    final Throttle throttle = resources.throttle(leading: true, trailing: true);
    final List<String> calls = [];

    throttle
      ..run(() => calls.add('first'))
      ..run(() => calls.add('last'));
    expect(calls, ['first']);

    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, ['first', 'last']);
  });

  testOptions('throttle takes its own duration, leading, and trailing', (
    tester,
    resources,
  ) async {
    final Throttle throttle = resources.throttle(
      duration: const Duration(seconds: 1),
      leading: false,
      trailing: true,
    );
    int calls = 0;

    throttle.run(() => calls++);
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 999));
    expect(calls, 0);
    await tester.pump(const Duration(milliseconds: 1));
    expect(calls, 1);
  });
}
