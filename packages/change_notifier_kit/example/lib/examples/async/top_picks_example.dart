import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/product_list_view.dart';
import 'package:material_ui/material_ui.dart';

/// Refreshes a failed notifier when the device is back online.
///
/// Written once on `AsyncNotifier`, it works with every `FutureNotifier` and
/// `StreamNotifier`.
mixin RefreshWhenOnline<T> on AsyncNotifier<T> {
  StateSource<bool> get connection;

  StateSubscription? _subscription;

  @override
  void onInitialize() {
    super.onInitialize();
    _subscription = connection.subscribe((isOnline) {
      if (isOnline && state.isError) refresh();
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}

class TopPicksNotifier extends FutureNotifier<List<Product>>
    with RefreshWhenOnline<List<Product>> {
  TopPicksNotifier(this.api);

  final ShopApi api;

  @override
  StateSource<bool> get connection => api.network.isOnline;

  @override
  Future<List<Product>> build() => api.fetchTopPicks();
}

/// A mixin on `AsyncNotifier` that adds a feature to any async notifier.
/// Go offline, pull to refresh, then go back online.
class TopPicksExample extends StatefulWidget {
  const TopPicksExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<TopPicksExample> createState() => _TopPicksExampleState();
}

class _TopPicksExampleState extends State<TopPicksExample>
    with StateResourcesMixin<TopPicksExample> {
  late final TopPicksNotifier topPicks = TopPicksNotifier(widget.api)
      .disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return AsyncStateBuilder(
      source: (context) => topPicks,
      dataBuilder: (context, products, child) =>
          ProductListView(products, onRefresh: topPicks.refresh),
    );
  }
}
