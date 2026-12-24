import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// A menu that changes the network conditions a page offers, and reopens the
/// page so they apply to its first load.
class SimulateMenu extends StatelessWidget {
  const SimulateMenu({
    super.key,
    required this.conditions,
    required this.onReopen,
  });

  final List<NetworkCondition> conditions;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Simulate',
      icon: const Icon(Icons.tune_rounded),
      onSelected: (action) => action(),
      itemBuilder: (context) {
        final NetworkCubit network = context.read<NetworkCubit>();

        return [
          for (final NetworkCondition condition in conditions)
            CheckedPopupMenuItem(
              value: () => network.toggle(condition),
              checked: network.isOn(condition),
              child: Text(condition.label),
            ),
          const PopupMenuDivider(),
          PopupMenuItem(
            value: onReopen,
            child: const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.replay_rounded),
              title: Text('Reopen page'),
            ),
          ),
        ];
      },
    );
  }
}
