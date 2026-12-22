import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:change_notifier_kit_example/widgets/search_field.dart';
import 'package:material_ui/material_ui.dart';

/// Searches as the user types, and remembers the last results.
class ProductSearchNotifier extends FutureNotifier<List<Product>>
    with NotifierResourcesMixin, ExAsyncStateCacheMixin<List<Product>> {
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
class ProductSearchExample extends StatefulWidget {
  const ProductSearchExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<ProductSearchExample> createState() => _ProductSearchExampleState();
}

class _ProductSearchExampleState extends State<ProductSearchExample>
    with StateResourcesMixin<ProductSearchExample> {
  late final ProductSearchNotifier search = ProductSearchNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SearchField(hintText: 'Search products', onChanged: search.search),
        Expanded(
          child: AsyncStateBuilder(
            source: (context) => search,
            loadingBuilder: (context, details) {
              final List<Product>? previous = search.exDataState?.data;
              return previous == null
                  ? const Center(child: CircularProgressIndicator())
                  : ProductListView(previous, isUpdating: true);
            },
            dataBuilder: (context, products, child) =>
                ProductListView(products),
          ),
        ),
      ],
    );
  }
}
