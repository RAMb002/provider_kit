import 'package:async_state/async_state.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/state_widgets.dart';
import 'package:state_widgets_example/notifier.dart';
import 'package:state_widgets_example/widgets/centered_text.dart';
import 'package:state_widgets_example/widgets/item_list.dart';
import 'package:state_widgets_example/widgets/load_buttons.dart';

class DefaultsOverrideExample extends StatefulWidget {
  const DefaultsOverrideExample({super.key});

  @override
  State<DefaultsOverrideExample> createState() =>
      _DefaultsOverrideExampleState();
}

class _DefaultsOverrideExampleState extends State<DefaultsOverrideExample> {
  final Notifier<AsyncState<List<String>>> _fruits = Notifier(
    const AsyncInitial(),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AsyncStateWidgetDefaults.override')),
      // Changes the loading and empty widgets, and the loading message, for
      // this screen only. The error widget stays the app's.
      body: AsyncStateWidgetDefaults.override(
        context: context,
        loadingBuilder: (context, details, isSliver) => Column(
          children: [
            const LinearProgressIndicator(),
            Expanded(child: CenteredText(details.message ?? '')),
          ],
        ),
        emptyBuilder: (context, onReload, isSliver) =>
            const CenteredText('No fruit today'),
        messageResolver: (context, message) =>
            message == 'Loading...' ? 'Picking fresh fruit...' : null,
        child: AsyncStateBuilder(
          source: (context) => _fruits,
          dataBuilder: (context, fruits, child) => ItemList(fruits),
        ),
      ),
      bottomNavigationBar: LoadControls(notifier: _fruits),
    );
  }
}
