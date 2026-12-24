import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/category_chips.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:material_ui/material_ui.dart';

typedef CategoryBrowserState = ({
  Category? category,
  AsyncState<List<Product>> products,
});

/// One state with the selected category, which exists even while loading,
/// and the products of that category, loaded by a task.
class CategoryBrowserNotifier extends StateNotifier<CategoryBrowserState>
    with NotifierResourcesMixin {
  CategoryBrowserNotifier(this.api)
    : super((category: null, products: const AsyncLoading())) {
    _products.startBuild();
  }

  final ShopApi api;

  late final FutureTask<List<Product>> _products = futureTask(
    build: () => api.fetchProducts(category: state.category),
    getState: () => state.products,
    setState: (products) =>
        state = (category: state.category, products: products),
  );

  void selectCategory(Category? category) {
    state = (category: category, products: state.products);
    _products.rebuild();
  }

  /// Lets views reload the products, without publishing or disposing.
  AsyncOperations get productsTask => _products;
}

/// `StateNotifier` with `futureTask`: the chips stay usable while the
/// products of the selected category load.
class CategoryBrowserExample extends StatefulWidget {
  const CategoryBrowserExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<CategoryBrowserExample> createState() => _CategoryBrowserExampleState();
}

class _CategoryBrowserExampleState extends State<CategoryBrowserExample>
    with StateResourcesMixin<CategoryBrowserExample> {
  late final CategoryBrowserNotifier browser = CategoryBrowserNotifier(
    widget.api,
  ).disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StateBuilder.select(
          source: (context) => browser,
          selector: (state) => state.category,
          builder: (context, category, child) => CategoryChips(
            selected: category,
            onSelected: browser.selectCategory,
          ),
        ),
        Expanded(
          child: StateBuilder.select(
            source: (context) => browser,
            selector: (state) => state.products,
            builder: (context, products, child) => AsyncStateView(
              state: products,
              operations: browser.productsTask,
              dataBuilder: (context, products, child) => ProductListView(
                products,
                onRefresh: browser.productsTask.refresh,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
