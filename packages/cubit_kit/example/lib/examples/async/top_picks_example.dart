import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/product_list_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Refreshes a failed Cubit when the device is back online.
///
/// Written once on `AsyncCubit`, it works with every `FutureCubit` and
/// `StreamCubit`.
mixin RefreshWhenOnline<T> on AsyncCubit<T> {
  NetworkCubit get network;

  @override
  void onInitialize() {
    super.onInitialize();
    network.onlineChanges.listen(_onOnlineChanged).disposeWith(this);
  }

  void _onOnlineChanged(bool isOnline) {
    if (isOnline && state.isError) refresh();
  }
}

class TopPicksCubit extends FutureCubit<List<Product>>
    with RefreshWhenOnline<List<Product>> {
  TopPicksCubit(this.api);

  final ShopApi api;

  @override
  NetworkCubit get network => api.network;

  @override
  Future<List<Product>> build() => api.fetchTopPicks();
}

/// A mixin on `AsyncCubit` that adds a feature to any async Cubit, and
/// `disposeWith`, which cancels its subscription.
class TopPicksExample extends StatelessWidget {
  const TopPicksExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => TopPicksCubit(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<TopPicksCubit>(),
        dataBuilder: (context, products, child) => ProductListView(
          products,
          onRefresh: () => context.read<TopPicksCubit>().refresh(),
        ),
      ),
    );
  }
}
