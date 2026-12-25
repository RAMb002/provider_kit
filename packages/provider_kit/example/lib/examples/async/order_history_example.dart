import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/account_widgets.dart';

/// Holds the account in use.
class AccountNotifier extends StateNotifier<Account> {
  AccountNotifier() : super(Account.personal);

  void switchTo(Account account) => state = account;
}

/// Loads the orders of one account.
class OrderHistoryNotifier extends FutureNotifier<List<PastOrder>> {
  OrderHistoryNotifier(this.api, this._account);

  final ShopApi api;

  Account _account;

  @override
  Future<List<PastOrder>> build() => api.fetchOrders(_account);

  /// Loads the orders of [account], unless they are the current ones.
  void showAccount(Account account) {
    if (account == _account) return;
    _account = account;
    rebuild();
  }
}

/// `ChangeNotifierProxyProvider`: a notifier that depends on another one. The
/// orders load again when the account changes.
class OrderHistoryExample extends StatelessWidget {
  const OrderHistoryExample({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (context) => AccountNotifier()),
        ChangeNotifierProxyProvider<AccountNotifier, OrderHistoryNotifier>(
          create: (context) => OrderHistoryNotifier(
            context.read<ShopApi>(),
            context.read<AccountNotifier>().state,
          ),
          update: (context, account, orders) =>
              orders!..showAccount(account.state),
        ),
      ],
      child: Column(
        children: [
          StateBuilder(
            source: (context) => context.source<AccountNotifier>(),
            builder: (context, account, child) => AccountSwitch(
              selected: account,
              onSelected: (account) =>
                  context.read<AccountNotifier>().switchTo(account),
            ),
          ),
          Expanded(
            child: AsyncStateBuilder(
              source: (context) => context.source<OrderHistoryNotifier>(),
              dataBuilder: (context, orders, child) => PastOrderList(orders),
            ),
          ),
        ],
      ),
    );
  }
}
