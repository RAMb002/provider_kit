import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/product_list_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the catalog when created.
class CatalogCubit extends FutureCubit<List<Product>> {
  CatalogCubit(this.api);

  final ShopApi api;

  @override
  Future<List<Product>> build() => api.fetchProducts();
}

/// `FutureCubit`: loading, data, empty, and errors with retry, plus pull to
/// refresh.
class CatalogExample extends StatelessWidget {
  const CatalogExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CatalogCubit(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<CatalogCubit>(),
        dataBuilder: (context, products, child) => ProductListView(
          products,
          onRefresh: () => context.read<CatalogCubit>().refresh(),
        ),
      ),
    );
  }
}
