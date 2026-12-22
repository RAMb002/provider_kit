import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';
import 'package:state_widgets_example/widgets/show_message.dart';

class StateListenerExample extends StatefulWidget {
  const StateListenerExample({super.key});

  @override
  State<StateListenerExample> createState() => _StateListenerExampleState();
}

class _StateListenerExampleState extends State<StateListenerExample> {
  final Notifier<int> _counter = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StateListener')),
      body: StateListener(
        source: (context) => _counter,
        listenWhen: (previous, current) => current % 5 == 0,
        listener: (context, count) => showMessage(context, 'Count is $count'),
        // The child never rebuilds.
        child: const CenteredText('Every fifth tap shows a message'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _counter.state++,
        child: const Icon(Icons.add),
      ),
    );
  }
}
