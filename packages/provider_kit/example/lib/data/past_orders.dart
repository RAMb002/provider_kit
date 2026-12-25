import 'package:provider_kit_example/data/models.dart';

/// The earlier orders of each account, newest first.
const Map<Account, List<PastOrder>> pastOrders = {
  Account.personal: [
    PastOrder(number: 4821, date: '12 March', total: 84.50),
    PastOrder(number: 4607, date: '27 February', total: 30),
    PastOrder(number: 4390, date: '3 February', total: 156.75),
  ],
  Account.work: [
    PastOrder(number: 4815, date: '11 March', total: 412),
    PastOrder(number: 4522, date: '19 February', total: 268.50),
  ],
};
