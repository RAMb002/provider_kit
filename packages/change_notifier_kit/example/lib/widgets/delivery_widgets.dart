import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/formatting.dart';
import 'package:material_ui/material_ui.dart';

/// The delivery options, with the [selected] one checked.
class DeliveryOptionPicker extends StatelessWidget {
  const DeliveryOptionPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final DeliveryOption selected;
  final ValueChanged<DeliveryOption> onChanged;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<DeliveryOption>(
      groupValue: selected,
      onChanged: (option) => onChanged(option!),
      child: Column(
        children: [
          for (final DeliveryOption option in DeliveryOption.values)
            RadioListTile<DeliveryOption>(
              value: option,
              title: Text(option.label),
              subtitle: Text(option.estimate),
              secondary: Text(
                option.fee == 0 ? 'Free' : formatPrice(option.fee),
              ),
            ),
        ],
      ),
    );
  }
}

/// An order total with its delivery fee.
class OrderTotalCard extends StatelessWidget {
  const OrderTotalCard({
    super.key,
    required this.subtotal,
    required this.option,
  });

  final double subtotal;
  final DeliveryOption option;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          spacing: 8,
          children: [
            _Line('Subtotal', formatPrice(subtotal)),
            _Line(
              option.label,
              option.fee == 0 ? 'Free' : formatPrice(option.fee),
            ),
            const Divider(),
            _Line(
              'Total',
              formatPrice(subtotal + option.fee),
              style: text.titleMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.style});

  final String label;
  final String value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(value, style: style),
      ],
    );
  }
}
