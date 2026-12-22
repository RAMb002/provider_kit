import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/widgets/status_view.dart';
import 'package:material_ui/material_ui.dart';

/// The loading, error, and empty views of every async widget in the app.
class ShopStateDefaults extends StatelessWidget {
  const ShopStateDefaults({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AsyncStateWidgetDefaults(
      initialBuilder: (context, isSliver) =>
          _fill(isSliver, const SizedBox.shrink()),
      loadingBuilder: (context, details, isSliver) =>
          _fill(isSliver, const Center(child: CircularProgressIndicator())),
      errorBuilder: (context, details, isSliver) => _fill(
        isSliver,
        StatusView(
          icon: details.code == 'offline'
              ? Icons.wifi_off_rounded
              : Icons.error_outline_rounded,
          title: details.code == 'offline'
              ? "You're offline"
              : 'Something went wrong',
          message: details.message,
          actionLabel: 'Try again',
          onAction: details.onRetry,
        ),
      ),
      emptyBuilder: (context, onRefresh, isSliver) => _fill(
        isSliver,
        StatusView(
          icon: Icons.inventory_2_outlined,
          title: 'Nothing here',
          message: 'Try another search, or check again later.',
          actionLabel: 'Refresh',
          onAction: onRefresh,
        ),
      ),
      child: child,
    );
  }

  static Widget _fill(bool isSliver, Widget child) {
    return isSliver
        ? SliverFillRemaining(hasScrollBody: false, child: child)
        : child;
  }
}
