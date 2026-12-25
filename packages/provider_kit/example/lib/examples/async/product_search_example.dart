import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/product_list_view.dart';
import 'package:provider_kit_example/widgets/search_field.dart';

/// Searches as the user types, and remembers the last results.
class ProductSearchNotifier extends FutureNotifier<List<Product>>
    with ExAsyncStateCacheMixin<List<Product>> {
  ProductSearchNotifier(this.api);

  final ShopApi api;

  String _query = '';

  @override
  Future<List<Product>> build() => api.fetchProducts(query: _query);

  /// Searches 300 ms after the last keystroke. A newer search makes the
  /// older one outdated, so its results never show.
  void search(String query) {
    debounceRun(() {
      _query = query;
      rebuild();
    });
  }
}

/// `debounceRun` and `ExAsyncStateCacheMixin`: the previous results stay on
/// screen while the next search loads.
class ProductSearchExample extends StatelessWidget {
  const ProductSearchExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ProductSearchNotifier(context.read<ShopApi>()),
      child: Column(
        children: [
          Builder(
            builder: (context) => SearchField(
              hintText: 'Search products',
              onChanged: (query) =>
                  context.read<ProductSearchNotifier>().search(query),
            ),
          ),
          Expanded(
            child: AsyncStateBuilder(
              source: (context) => context.source<ProductSearchNotifier>(),
              loadingBuilder: (context, details) {
                final List<Product>? previous = context
                    .source<ProductSearchNotifier>()
                    .exDataState
                    ?.data;
                return previous == null
                    ? const Center(child: CircularProgressIndicator())
                    : ProductListView(previous, isUpdating: true);
              },
              dataBuilder: (context, products, child) =>
                  ProductListView(products),
            ),
          ),
        ],
      ),
    );
  }
}
