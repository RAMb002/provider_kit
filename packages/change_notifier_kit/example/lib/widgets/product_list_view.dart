import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/feedback.dart';
import 'package:change_notifier_kit_example/widgets/product_tile.dart';
import 'package:material_ui/material_ui.dart';

/// A scrolling list of products.
class ProductListView extends StatelessWidget {
  const ProductListView(
    this.products, {
    super.key,
    this.onRefresh,
    this.onEndReached,
    this.isUpdating = false,
    this.trailingBuilder,
    this.footer,
  });

  final List<Product> products;

  /// Enables pull to refresh.
  final Future<void> Function()? onRefresh;

  /// Called when the list is scrolled near its end.
  final VoidCallback? onEndReached;

  /// Fades the list while newer results load.
  final bool isUpdating;

  final Widget Function(Product product)? trailingBuilder;

  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    Widget list = ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: products.length + (footer == null ? 0 : 1),
      separatorBuilder: (context, index) =>
          const Divider(height: 1, indent: 80),
      itemBuilder: (context, index) {
        if (index == products.length) return footer!;
        final Product product = products[index];
        return ProductTile(product, trailing: trailingBuilder?.call(product));
      },
    );

    final VoidCallback? onEndReached = this.onEndReached;
    if (onEndReached != null) {
      list = NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.extentAfter < 200) onEndReached();
          return false;
        },
        child: list,
      );
    }

    final Future<void> Function()? onRefresh = this.onRefresh;
    if (onRefresh != null) {
      list = RefreshIndicator(
        onRefresh: () async {
          try {
            await onRefresh();
          } on Object {
            // A failed refresh keeps the current products on screen.
            if (context.mounted) {
              showMessage(
                context,
                "Couldn't refresh. Showing the last results.",
              );
            }
          }
        },
        child: list,
      );
    }

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 150),
      opacity: isUpdating ? 0.5 : 1,
      child: list,
    );
  }
}
