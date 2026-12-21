import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/data/fake_loader.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/item_list.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';

class MultiAsyncStateBuilderExample extends StatefulWidget {
  const MultiAsyncStateBuilderExample({super.key});

  @override
  State<MultiAsyncStateBuilderExample> createState() =>
      _MultiAsyncStateBuilderExampleState();
}

class _MultiAsyncStateBuilderExampleState
    extends State<MultiAsyncStateBuilderExample> {
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );
  final Notifier<AsyncState<List<String>>> _vegetables = Notifier(
    const AsyncInitial(),
  );

  @override
  void initState() {
    super.initState();
    // While any notifier is initial, the widget shows the initial state, so
    // both start loading.
    loadItems((state) => _fruits.state = state, fruits);
    loadItems((state) => _vegetables.state = state, vegetables);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateBuilder.multi')),
      // Both notifiers show as one: an error in either shows the error, with
      // one retry for both, and a loading one shows the loading state.
      body: AsyncStateBuilder.multi(
        source: () => (fruits: _fruits.watch, vegetables: _vegetables.watch),
        dataBuilder: (context, basket, child) =>
            ItemList([...basket.fruits.data, ...basket.vegetables.data]),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoadControls(label: 'Fruits', notifier: _fruits),
          LoadControls(
            label: 'Vegetables',
            items: vegetables,
            notifier: _vegetables,
          ),
        ],
      ),
    );
  }
}
