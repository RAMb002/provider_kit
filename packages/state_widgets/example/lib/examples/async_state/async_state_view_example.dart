import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/widgets/item_list.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';

class AsyncStateViewExample extends StatefulWidget {
  const AsyncStateViewExample({super.key});

  @override
  State<AsyncStateViewExample> createState() => _AsyncStateViewExampleState();
}

class _AsyncStateViewExampleState extends State<AsyncStateViewExample> {
  // An AsyncState you already have, here in a widget's state. AsyncStateView
  // shows it, and subscribes to nothing.
  AsyncState<List<String>> _fruits = const AsyncInitial();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateView')),
      body: AsyncStateView(
        state: _fruits,
        dataBuilder: (context, fruits, child) => ItemList(fruits),
      ),
      bottomNavigationBar: LoadButtons(
        state: _fruits,
        emit: (state) {
          if (mounted) setState(() => _fruits = state);
        },
      ),
    );
  }
}
