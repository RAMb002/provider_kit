import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/add_fruit_buttons.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';

class MultiStateBuilderExample extends StatefulWidget {
  const MultiStateBuilderExample({super.key});

  @override
  State<MultiStateBuilderExample> createState() =>
      _MultiStateBuilderExampleState();
}

class _MultiStateBuilderExampleState extends State<MultiStateBuilderExample> {
  final Notifier<int> _apples = Notifier(0);
  final Notifier<int> _oranges = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StateBuilder.multi')),
      body: StateBuilder.multi(
        source: () => (apples: _apples.watch, oranges: _oranges.watch),
        builder: (context, basket, child) =>
            CenteredText('${basket.apples} apples, ${basket.oranges} oranges'),
      ),
      bottomNavigationBar: AddFruitButtons(apples: _apples, oranges: _oranges),
    );
  }
}
