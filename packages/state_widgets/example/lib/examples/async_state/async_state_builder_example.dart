import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/item_list.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';

class AsyncStateBuilderExample extends StatefulWidget {
  const AsyncStateBuilderExample({super.key});

  @override
  State<AsyncStateBuilderExample> createState() =>
      _AsyncStateBuilderExampleState();
}

class _AsyncStateBuilderExampleState extends State<AsyncStateBuilderExample> {
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateBuilder')),
      // Only dataBuilder is given: the other states show the app's defaults.
      body: AsyncStateBuilder(
        source: (context) => _fruits,
        dataBuilder: (context, fruits, child) => ItemList(fruits),
      ),
      bottomNavigationBar: LoadControls(notifier: _fruits),
    );
  }
}
