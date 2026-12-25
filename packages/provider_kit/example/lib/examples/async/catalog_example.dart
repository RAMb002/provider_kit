import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/product_list_view.dart';

/// Loads the catalog when created.
class CatalogNotifier extends FutureNotifier<List<Product>> {
  CatalogNotifier(this.api);

  final ShopApi api;

  @override
  Future<List<Product>> build() => api.fetchProducts();
}

/// `FutureNotifier`: loading, data, empty, and errors with retry, plus pull
/// to refresh.
class CatalogExample extends StatelessWidget {
  const CatalogExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => CatalogNotifier(context.read<ShopApi>()),
      child: AsyncStateBuilder(
        source: (context) => context.source<CatalogNotifier>(),
        dataBuilder: (context, products, child) => ProductListView(
          products,
          onRefresh: () => context.read<CatalogNotifier>().refresh(),
        ),
      ),
    );
  }
}
