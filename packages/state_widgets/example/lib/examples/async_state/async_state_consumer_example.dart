import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/item_list.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';
import 'package:state_widgets_example/widgets/show_message.dart';

class AsyncStateConsumerExample extends StatefulWidget {
  const AsyncStateConsumerExample({super.key});

  @override
  State<AsyncStateConsumerExample> createState() =>
      _AsyncStateConsumerExampleState();
}

class _AsyncStateConsumerExampleState extends State<AsyncStateConsumerExample> {
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateConsumer')),
      body: AsyncStateConsumer(
        source: (context) => _fruits,
        onData: (context, fruits) =>
            showMessage(context, 'Loaded ${fruits.length} fruits'),
        dataBuilder: (context, fruits, child) => ItemList(fruits),
      ),
      bottomNavigationBar: LoadControls(notifier: _fruits),
    );
  }
}
