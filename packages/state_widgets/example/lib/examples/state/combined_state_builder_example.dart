import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/add_fruit_buttons.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';

class CombinedStateBuilderExample extends StatefulWidget {
  const CombinedStateBuilderExample({super.key});

  @override
  State<CombinedStateBuilderExample> createState() =>
      _CombinedStateBuilderExampleState();
}

class _CombinedStateBuilderExampleState
    extends State<CombinedStateBuilderExample> {
  final Notifier<int> _apples = Notifier(0);
  final Notifier<int> _oranges = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('StateBuilder.combine')),
      body: StateBuilder.combine(
        source: (context) => (apples: _apples.watch, oranges: _oranges.watch),
        builder: (context, basket, child) =>
            CenteredText('${basket.apples} apples, ${basket.oranges} oranges'),
      ),
      bottomNavigationBar: AddFruitButtons(apples: _apples, oranges: _oranges),
    );
  }
}
