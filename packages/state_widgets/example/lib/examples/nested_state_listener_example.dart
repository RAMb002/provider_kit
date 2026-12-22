import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';
import 'package:state_widgets_example/widgets/show_message.dart';

class NestedStateListenerExample extends StatefulWidget {
  const NestedStateListenerExample({super.key});

  @override
  State<NestedStateListenerExample> createState() =>
      _NestedStateListenerExampleState();
}

class _NestedStateListenerExampleState
    extends State<NestedStateListenerExample> {
  final Notifier<int> _apples = Notifier(0);
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NestedStateListener')),
      // Nests listeners of any kind around one child.
      body: NestedStateListener(
        listeners: [
          StateListener(
            source: (context) => _apples,
            listener: (context, apples) =>
                showMessage(context, '$apples apples'),
          ),
          AsyncStateListener(
            source: (context) => _fruits,
            onData: (context, fruits) =>
                showMessage(context, 'Loaded ${fruits.length} fruits'),
            onError: (context, details) =>
                showMessage(context, details.message),
          ),
        ],
        child: const CenteredText(
          'Add an apple or load the fruits to see a message',
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: () => _apples.state++,
            child: const Text('Add apple'),
          ),
          LoadControls(label: 'Fruits', notifier: _fruits),
        ],
      ),
    );
  }
}
