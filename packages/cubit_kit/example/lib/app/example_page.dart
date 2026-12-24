import 'package:cubit_kit_example/app/example_entry.dart';
import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/example_scaffold.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Opens [entry] with a network of its own, so the conditions set on one page
/// never affect another.
class ExamplePage extends StatefulWidget {
  const ExamplePage(this.entry, {super.key});

  final ExampleEntry entry;

  @override
  State<ExamplePage> createState() => _ExamplePageState();
}

class _ExamplePageState extends State<ExamplePage> {
  /// Changes to recreate the example, with new Cubits and Blocs.
  int _opening = 0;

  @override
  Widget build(BuildContext context) {
    final ExampleEntry entry = widget.entry;

    return BlocProvider(
      create: (context) => NetworkCubit(),
      child: RepositoryProvider(
        create: (context) => ShopApi(context.read<NetworkCubit>()),
        dispose: (api) => api.dispose(),
        child: ExampleScaffold(
          title: entry.title,
          tip: entry.tip,
          conditions: entry.conditions,
          onReopen: () => setState(() => _opening++),
          body: KeyedSubtree(key: ValueKey(_opening), child: entry.page),
        ),
      ),
    );
  }
}
