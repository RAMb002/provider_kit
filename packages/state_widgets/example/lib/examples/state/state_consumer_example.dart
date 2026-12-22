import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';
import 'package:state_widgets_example/widgets/show_message.dart';

class StateConsumerExample extends StatefulWidget {
  const StateConsumerExample({super.key});

  @override
  State<StateConsumerExample> createState() => _StateConsumerExampleState();
}

class _StateConsumerExampleState extends State<StateConsumerExample> {
  final Notifier<int> _counter = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StateConsumer')),
      body: StateConsumer(
        source: (context) => _counter,
        listenWhen: (previous, current) => current % 5 == 0,
        listener: (context, count) => showMessage(context, 'Count is $count'),
        builder: (context, count, child) => CenteredText('Count: $count'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _counter.state++,
        child: const Icon(Icons.add),
      ),
    );
  }
}
