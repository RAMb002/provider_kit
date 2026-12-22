import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';
import 'package:state_widgets_example/widgets/show_message.dart';

class AsyncStateListenerExample extends StatefulWidget {
  const AsyncStateListenerExample({super.key});

  @override
  State<AsyncStateListenerExample> createState() =>
      _AsyncStateListenerExampleState();
}

class _AsyncStateListenerExampleState extends State<AsyncStateListenerExample> {
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateListener')),
      body: AsyncStateListener(
        source: (context) => _fruits,
        onLoading: (context, details) => showMessage(context, 'Loading...'),
        onData: (context, fruits) =>
            showMessage(context, 'Loaded ${fruits.length} fruits'),
        onError: (context, details) => showMessage(context, details.message),
        onEmpty: (context, onReload) => showMessage(context, 'No fruit today'),
        child: const CenteredText('Load to see a message'),
      ),
      bottomNavigationBar: LoadControls(notifier: _fruits),
    );
  }
}
