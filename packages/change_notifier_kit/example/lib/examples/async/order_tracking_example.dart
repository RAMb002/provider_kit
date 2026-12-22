import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/order_timeline.dart';
import 'package:material_ui/material_ui.dart';

/// Follows an order: every status the stream sends becomes the new data.
class OrderTrackingNotifier extends StreamNotifier<OrderStatus> {
  OrderTrackingNotifier(this.api);

  final ShopApi api;

  @override
  Stream<OrderStatus> build() => api.trackOrder();
}

/// `StreamNotifier`: live updates from a stream.
class OrderTrackingExample extends StatefulWidget {
  const OrderTrackingExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<OrderTrackingExample> createState() => _OrderTrackingExampleState();
}

class _OrderTrackingExampleState extends State<OrderTrackingExample>
    with StateResourcesMixin<OrderTrackingExample> {
  late final OrderTrackingNotifier order = OrderTrackingNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return AsyncStateBuilder(
      source: (context) => order,
      dataBuilder: (context, status, child) => OrderTimeline(status: status),
    );
  }
}
