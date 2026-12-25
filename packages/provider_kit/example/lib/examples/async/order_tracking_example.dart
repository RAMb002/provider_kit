import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/order_timeline.dart';

/// Follows an order: every status the stream sends becomes the new data.
class OrderTrackingNotifier extends StreamNotifier<OrderStatus> {
  OrderTrackingNotifier(this.api);

  final ShopApi api;

  @override
  Stream<OrderStatus> build() => api.trackOrder();
}

/// `StreamNotifier`: live updates from a stream.
class OrderTrackingExample extends StatelessWidget {
  const OrderTrackingExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => OrderTrackingNotifier(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<OrderTrackingNotifier>(),
        dataBuilder: (context, status, child) => OrderTimeline(status: status),
      ),
    );
  }
}
