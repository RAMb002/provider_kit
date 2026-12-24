import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/product_list_view.dart';
import 'package:cubit_kit_example/widgets/search_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

/// Searches as the user types.
class ProductSearchCubit extends FutureCubit<List<Product>> {
  ProductSearchCubit(this.api);

  final ShopApi api;

  String _query = '';

  @override
  Future<List<Product>> build() => api.fetchProducts(query: _query);

  /// Searches 300 ms after the last keystroke.
  ///
  /// `rebuild()` would show loading. `invalidate()` and `refresh()` replace
  /// the running search too, but keep the last results on screen.
  void search(String query) {
    debounceRun(() {
      _query = query;
      invalidate();
      refresh();
    });
  }
}

/// `debounceRun`, and `invalidate` with `refresh`: the previous results stay
/// on screen while the next search loads.
class ProductSearchExample extends StatelessWidget {
  const ProductSearchExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProductSearchCubit(context.read<ShopApi>()),
      child: Column(
        children: [
          Builder(
            builder: (context) => SearchField(
              hintText: 'Search products',
              onChanged: (query) =>
                  context.read<ProductSearchCubit>().search(query),
            ),
          ),
          Expanded(
            child: AsyncStateBuilder(
              source: (context) => context.source<ProductSearchCubit>(),
              dataBuilder: (context, products, child) =>
                  ProductListView(products),
            ),
          ),
        ],
      ),
    );
  }
}
