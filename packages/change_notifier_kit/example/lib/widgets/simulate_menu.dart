import 'package:change_notifier_kit_example/data/network_simulator.dart';
import 'package:material_ui/material_ui.dart';

/// A menu that changes the network conditions a page offers, and reopens the
/// page so they apply to its first load.
class SimulateMenu extends StatelessWidget {
  const SimulateMenu({
    super.key,
    required this.network,
    required this.conditions,
    required this.onReopen,
  });

  final NetworkSimulator network;
  final List<NetworkCondition> conditions;
  final VoidCallback onReopen;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<VoidCallback>(
      tooltip: 'Simulate',
      icon: const Icon(Icons.tune_rounded),
      onSelected: (action) => action(),
      itemBuilder: (context) => [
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
      ],
    );
  }
}
