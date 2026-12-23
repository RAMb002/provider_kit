import 'dart:async';

import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Host extends ChangeNotifier with NotifierResourcesMixin {}

class _ControllerWidget extends StatefulWidget {
  const _ControllerWidget();

  @override
  State<_ControllerWidget> createState() => _ControllerWidgetState();
}

class _ControllerWidgetState extends State<_ControllerWidget>
    with StateResourcesMixin<_ControllerWidget> {
  late final TextEditingController search = TextEditingController(text: 'apple')
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return Text(search.text, textDirection: TextDirection.ltr);
  }
}

/// A [ChangeNotifier] that records its disposal.
class _Resource extends ChangeNotifier {
  bool isDisposed = false;

  @override
  void dispose() {
    isDisposed = true;
    super.dispose();
  }
}

void main() {
  group('disposeWith', () {
    test('disposes a ChangeNotifier with its owner', () {
      final _Host host = _Host();
      final _Resource resource = _Resource();

      expect(resource.disposeWith(host), same(resource));
      expect(resource.isDisposed, isFalse);

      host.dispose();

      expect(resource.isDisposed, isTrue);
    });

    test('disposes a task and a mutation with their owner', () {
      final _Host host = _Host();
      final FutureTask<int> task = FutureTask<int>(
        build: () async => 1,
        getState: AsyncInitial<int>.new,
        setState: (_) {},
      ).disposeWith(host);
      final Mutation<int> mutation = Mutation<int>().disposeWith(host);
      final MutationGroup<int> group = MutationGroup<int>().disposeWith(host);
      final Mutation<int> grouped = group('item');

      host.dispose();

      expect(task.isDisposed, isTrue);
      expect(mutation.isDisposed, isTrue);
      expect(grouped.isDisposed, isTrue);
    });

    test('cancels a stream subscription with its owner', () async {
      final _Host host = _Host();
      final StreamController<int> events = StreamController<int>();
      addTearDown(events.close);

      final StreamSubscription<int> subscription = events.stream
          .listen((_) {})
          .disposeWith(host);

      expect(events.hasListener, isTrue);

      host.dispose();
      await pumpEventQueue();

      expect(events.hasListener, isFalse);
      expect(subscription, isA<StreamSubscription<int>>());
    });

    test('cancels a timer with its owner', () {
      final _Host host = _Host();
      final Timer timer = Timer(
        const Duration(days: 1),
        () {},
      ).disposeWith(host);

      expect(timer.isActive, isTrue);

      host.dispose();

      expect(timer.isActive, isFalse);
    });

    test('disposes a resource at once when its owner is disposed', () {
      final _Host host = _Host()..dispose();
      final _Resource resource = _Resource();

      expect(
        () => resource.disposeWith(host),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('after it has been disposed'),
          ),
        ),
      );
      expect(resource.isDisposed, isTrue);
    });

    testWidgets('disposes a controller with its State', (tester) async {
      await tester.pumpWidget(const _ControllerWidget());

      final _ControllerWidgetState state = tester.state(
        find.byType(_ControllerWidget),
      );
      expect(find.text('apple'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());

      expect(() => state.search.addListener(() {}), throwsFlutterError);
    });
  });
}
