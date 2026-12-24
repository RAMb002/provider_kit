import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/category_chips.dart';
import 'package:cubit_kit_example/widgets/product_list_view.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

typedef CategoryBrowserState = ({
  Category? category,
  AsyncState<List<Product>> products,
});

/// One state with the selected category, which exists even while loading,
/// and the products of that category, loaded by a task.
class CategoryBrowserCubit extends SourceCubit<CategoryBrowserState> {
  CategoryBrowserCubit(this.api)
    : super((category: null, products: const AsyncLoading())) {
    productsTask.startBuild();
  }

  final ShopApi api;

  late final FutureTask<List<Product>> productsTask = futureTask(
    build: () => api.fetchProducts(category: state.category),
    getState: () => state.products,
    setState: (products) =>
        emit((category: state.category, products: products)),
  );

  void selectCategory(Category? category) {
    emit((category: category, products: state.products));
    productsTask.rebuild();
  }
}

/// `futureTask` in a Cubit with a single state object: the chips stay usable
/// while the products of the selected category load.
class CategoryBrowserExample extends StatelessWidget {
  const CategoryBrowserExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => CategoryBrowserCubit(context.read<ShopApi>()),
      child: Column(
        children: [
          StateBuilder.select(
            source: (context) => context.source<CategoryBrowserCubit>(),
            selector: (state) => state.category,
            builder: (context, category, child) => CategoryChips(
              selected: category,
              onSelected: (category) =>
                  context.read<CategoryBrowserCubit>().selectCategory(category),
            ),
          ),
          Expanded(
            child: StateBuilder.select(
              source: (context) => context.source<CategoryBrowserCubit>(),
              selector: (state) => state.products,
              builder: (context, products, child) => AsyncStateView(
                state: products,
                operations: context.source<CategoryBrowserCubit>().productsTask,
                dataBuilder: (context, products, child) =>
                    ProductListView(products),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
