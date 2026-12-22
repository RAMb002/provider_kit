import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/delivery_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// `StateField`: a single value set from the UI, without a notifier class.
class DeliveryOptionsExample extends StatefulWidget {
  const DeliveryOptionsExample({super.key});

  @override
  State<DeliveryOptionsExample> createState() => _DeliveryOptionsExampleState();
}

class _DeliveryOptionsExampleState extends State<DeliveryOptionsExample>
    with StateResourcesMixin<DeliveryOptionsExample> {
  late final StateField<DeliveryOption> delivery = stateField(
    DeliveryOption.standard,
  );

  @override
  Widget build(BuildContext context) {
    return StateBuilder(
      source: (context) => delivery,
      builder: (context, option, child) => ListView(
        children: [
          DeliveryOptionPicker(
            selected: option,
            onChanged: (option) => delivery.state = option,
          ),
          OrderTotalCard(subtotal: 84.50, option: option),
        ],
      ),
    );
  }
}
