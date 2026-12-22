import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:material_ui/material_ui.dart';

/// Loads the catalog when created.
class CatalogNotifier extends FutureNotifier<List<Product>> {
  CatalogNotifier(this.api);

  final ShopApi api;

  @override
  Future<List<Product>> build() => api.fetchProducts();
}

/// `FutureNotifier`: loading, data, empty, and errors with retry, plus pull
/// to refresh.
class CatalogExample extends StatefulWidget {
  const CatalogExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<CatalogExample> createState() => _CatalogExampleState();
}

class _CatalogExampleState extends State<CatalogExample>
    with StateResourcesMixin<CatalogExample> {
  late final CatalogNotifier catalog = CatalogNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return AsyncStateBuilder(
      source: (context) => catalog,
      dataBuilder: (context, products, child) =>
          ProductListView(products, onRefresh: catalog.refresh),
    );
  }
}
