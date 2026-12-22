import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/app/example_entry.dart';
import 'package:change_notifier_kit_example/data/network_simulator.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/example_scaffold.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [entry] with a network of its own, so the conditions set on one page
/// never affect another.
class ExamplePage extends StatefulWidget {
  const ExamplePage(this.entry, {super.key});

  final ExampleEntry entry;

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage>
    with StateResourcesMixin<ExamplePage> {
  late final NetworkSimulator network = NetworkSimulator().disposeWith(this);

  late final ShopApi api = ShopApi(network);

  /// Changes to recreate the example, with new notifiers.
  int _opening = 0;

  @override
  Widget build(BuildContext context) {
    final ExampleEntry entry = widget.entry;

    return ExampleScaffold(
      title: entry.title,
      tip: entry.tip,
      network: network,
      conditions: entry.conditions,
      onReopen: () => setState(() => _opening++),
      body: KeyedSubtree(key: ValueKey(_opening), child: entry.builder(api)),
    );
  }
}
