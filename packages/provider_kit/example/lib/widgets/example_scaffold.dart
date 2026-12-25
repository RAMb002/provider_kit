import 'package:material_ui/material_ui.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/network_simulator.dart';
import 'package:provider_kit_example/widgets/simulate_menu.dart';

/// The frame of every example: a title, a tip, the Simulate menu when the
/// page offers [conditions], and a banner while offline.
class ExampleScaffold extends StatelessWidget {
  const ExampleScaffold({
    super.key,
    required this.title,
    required this.conditions,
    required this.onReopen,
    required this.body,
    this.tip,
  });

  final String title;
  final List<NetworkCondition> conditions;
  final VoidCallback onReopen;
  final Widget body;

  /// What to try on this page.
  final String? tip;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colors = theme.colorScheme;
    final String? tip = this.tip;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (conditions.isNotEmpty)
            SimulateMenu(conditions: conditions, onReopen: onReopen),
        ],
      ),
      body: Column(
        children: [
          StateBuilder(
            source: (context) => context.source<NetworkSimulator>().isOnline,
            builder: (context, isOnline, child) => AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: isOnline ? const SizedBox(width: double.infinity) : child,
            ),
            child: Container(
              width: double.infinity,
              color: colors.errorContainer,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Offline. Requests will fail until you reconnect.',
                style: TextStyle(color: colors.onErrorContainer),
              ),
            ),
          ),
          if (tip != null)
            Container(
              width: double.infinity,
              color: colors.surfaceContainerHigh,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                spacing: 12,
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                  Expanded(child: Text(tip, style: theme.textTheme.bodySmall)),
                ],
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}
