import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/widgets/simulate_menu.dart';
import 'package:material_ui/material_ui.dart';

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
          StateBuilder.select(
            source: (context) => context.source<NetworkCubit>(),
            selector: (conditions) =>
                conditions.contains(NetworkCondition.offline),
            builder: (context, isOffline, child) => AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: isOffline ? child : const SizedBox(width: double.infinity),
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
