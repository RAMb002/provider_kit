import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';

class StateBuilderExample extends StatefulWidget {
  const StateBuilderExample({super.key});

  @override
  State<StateBuilderExample> createState() => _StateBuilderExampleState();
}

class _StateBuilderExampleState extends State<StateBuilderExample> {
  final Notifier<int> _counter = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StateBuilder')),
      body: StateBuilder(
        source: (context) => _counter,
        builder: (context, count, child) => CenteredText('Count: $count'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _counter.state++,
        child: const Icon(Icons.add),
      ),
    );
  }
}
