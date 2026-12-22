import 'package:change_notifier_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// The steps of an order, done up to [status].
class OrderTimeline extends StatelessWidget {
  const OrderTimeline({super.key, required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Order #4821', style: theme.textTheme.titleLarge),
        Text(
          status == OrderStatus.delivered ? 'Delivered' : 'On its way',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        for (final OrderStatus step in OrderStatus.values)
          _Step(
            step.label,
            isDone: step.index <= status.index,
            isCurrent: step == status,
            isLast: step == OrderStatus.delivered,
          ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(
    this.label, {
    required this.isDone,
    required this.isCurrent,
    required this.isLast,
  });

  final String label;
  final bool isDone;
  final bool isCurrent;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final Color color = isDone ? colors.primary : colors.outlineVariant;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(
                isDone ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: color,
              ),
              if (!isLast) Expanded(child: Container(width: 2, color: color)),
            ],
          ),
          const SizedBox(width: 16),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 32),
            child: Text(
              label,
              style: TextStyle(
                fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                color: isDone ? colors.onSurface : colors.outline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
