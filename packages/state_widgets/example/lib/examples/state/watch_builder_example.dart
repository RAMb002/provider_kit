import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/add_fruit_buttons.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';

class WatchBuilderExample extends StatefulWidget {
  const WatchBuilderExample({super.key});

  @override
  State<WatchBuilderExample> createState() => _WatchBuilderExampleState();
}

class _WatchBuilderExampleState extends State<WatchBuilderExample> {
  final Notifier<int> _apples = Notifier(0);
  final Notifier<int> _oranges = Notifier(0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('WatchBuilder')),
      body: WatchBuilder(
        builder: (context, child) {
          final int apples = _apples.watch;
          final int oranges = _oranges.watch;

          return CenteredText('${apples + oranges} fruits');
        },
      ),
      bottomNavigationBar: AddFruitButtons(apples: _apples, oranges: _oranges),
    );
  }
}
