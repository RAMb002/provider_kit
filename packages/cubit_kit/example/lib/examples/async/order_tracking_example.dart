import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/order_timeline.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Follows an order: every status the stream sends becomes the new data.
class OrderTrackingCubit extends StreamCubit<OrderStatus> {
  OrderTrackingCubit(this.api);

  final ShopApi api;

  @override
  Stream<OrderStatus> build() => api.trackOrder();
}

/// `StreamCubit`: live updates from a stream.
class OrderTrackingExample extends StatelessWidget {
  const OrderTrackingExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => OrderTrackingCubit(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<OrderTrackingCubit>(),
        dataBuilder: (context, status, child) => OrderTimeline(status: status),
      ),
    );
  }
}
