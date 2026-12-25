import 'package:material_ui/material_ui.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/widgets/formatting.dart';

/// Switches between the accounts.
class AccountSwitch extends StatelessWidget {
  const AccountSwitch({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final Account selected;
  final ValueChanged<Account> onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SegmentedButton<Account>(
        segments: [
          for (final Account account in Account.values)
            ButtonSegment(value: account, label: Text(account.label)),
        ],
        selected: {selected},
        onSelectionChanged: (selection) => onSelected(selection.single),
      ),
    );
  }
}

/// The orders of an account, newest first.
class PastOrderList extends StatelessWidget {
  const PastOrderList(this.orders, {super.key});

  final List<PastOrder> orders;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: orders.length,
      separatorBuilder: (context, index) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final PastOrder order = orders[index];

        return ListTile(
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text('Order #${order.number}'),
          subtitle: Text(order.date),
          trailing: Text(formatPrice(order.total)),
        );
      },
    );
  }
}
