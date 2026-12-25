import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit_example/app/example_entry.dart';
import 'package:provider_kit_example/data/network_simulator.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/example_scaffold.dart';

/// Opens [entry] with its own network, so the conditions set on one page
/// never affect another.
class ExamplePage extends StatefulWidget {
  const ExamplePage(this.entry, {super.key});

  final ExampleEntry entry;

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  /// Changes to recreate the example, with new notifiers.
  int _opening = 0;

  @override
  Widget build(BuildContext context) {
    final ExampleEntry entry = widget.entry;

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => NetworkSimulator()),
        Provider(
          create: (context) => ShopApi(context.read<NetworkSimulator>()),
        ),
      ],
      child: ExampleScaffold(
        title: entry.title,
        tip: entry.tip,
        conditions: entry.conditions,
        onReopen: () => setState(() => _opening++),
        body: KeyedSubtree(key: ValueKey(_opening), child: entry.page),
      ),
    );
  }
}
