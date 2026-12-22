import 'package:change_notifier_kit_example/app/example_entry.dart';
import 'package:change_notifier_kit_example/data/network_simulator.dart';
import 'package:change_notifier_kit_example/examples/async/catalog_example.dart';
import 'package:change_notifier_kit_example/examples/async/order_tracking_example.dart';
import 'package:change_notifier_kit_example/examples/async/product_search_example.dart';
import 'package:change_notifier_kit_example/examples/async/top_picks_example.dart';
import 'package:change_notifier_kit_example/examples/recipes/infinite_scroll_example.dart';
import 'package:change_notifier_kit_example/examples/recipes/wishlist_example.dart';
import 'package:change_notifier_kit_example/examples/resources/category_browser_example.dart';
import 'package:change_notifier_kit_example/examples/resources/review_form_example.dart';
import 'package:change_notifier_kit_example/examples/resources/store_finder_example.dart';
import 'package:change_notifier_kit_example/examples/state/cart_example.dart';
import 'package:change_notifier_kit_example/examples/state/delivery_options_example.dart';
import 'package:material_ui/material_ui.dart';

/// Every page of the example app, grouped like the README.
final List<ExampleSection> exampleSections = [
  ExampleSection('State', [
    ExampleEntry(
      title: 'Cart',
      features: 'StateNotifier · StateBuilder.select',
      icon: Icons.shopping_cart_outlined,
      tip: 'Only the row you change and the summary bar rebuild.',
      builder: (api) => const CartExample(),
    ),
    ExampleEntry(
      title: 'Delivery options',
      features: 'StateField',
      icon: Icons.local_shipping_outlined,
      builder: (api) => const DeliveryOptionsExample(),
    ),
  ]),
  ExampleSection('Async state', [
    ExampleEntry(
      title: 'Catalog',
      features: 'FutureNotifier · refresh · retry',
      icon: Icons.storefront_outlined,
      tip: 'Turn on a condition, then reopen the page or pull to refresh.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.noResults,
        NetworkCondition.slowNetwork,
      ],
      builder: (api) => CatalogExample(api: api),
    ),
    ExampleEntry(
      title: 'Search',
      features: 'debounceRun · rebuild · ExAsyncStateCacheMixin',
      icon: Icons.search_rounded,
      tip: 'Type to search. With a slow network, the last results stay while the next ones load.',
      conditions: [
        NetworkCondition.slowNetwork,
        NetworkCondition.noResults,
        NetworkCondition.failNextRequest,
      ],
      builder: (api) => ProductSearchExample(api: api),
    ),
    ExampleEntry(
      title: 'Order tracking',
      features: 'StreamNotifier',
      icon: Icons.inventory_2_outlined,
      tip: 'The order moves to its next step every two seconds.',
      conditions: [NetworkCondition.offline],
      builder: (api) => OrderTrackingExample(api: api),
    ),
    ExampleEntry(
      title: 'Top picks',
      features: 'Mixin on AsyncNotifier · onInitialize',
      icon: Icons.auto_awesome_outlined,
      tip: 'Go offline and reopen the page, then reconnect. It reloads by itself.',
      conditions: [NetworkCondition.offline],
      builder: (api) => TopPicksExample(api: api),
    ),
  ]),
  ExampleSection('Resources', [
    ExampleEntry(
      title: 'Write a review',
      features: 'ResourceNotifier · stateField · mutation · .combine',
      icon: Icons.rate_review_outlined,
      tip: 'Turn on "Fail next request" to see the error message.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.slowNetwork,
      ],
      builder: (api) => ReviewFormExample(api: api),
    ),
    ExampleEntry(
      title: 'Browse by category',
      features: 'StateNotifier · futureTask',
      icon: Icons.category_outlined,
      tip: 'With a slow network, the chips stay usable while a category loads.',
      conditions: [NetworkCondition.slowNetwork, NetworkCondition.noResults],
      builder: (api) => CategoryBrowserExample(api: api),
    ),
    ExampleEntry(
      title: 'Store finder',
      features: 'disposeWith · AsyncTask mixin · debounceRun',
      icon: Icons.location_on_outlined,
      tip: 'Go offline, edit the postcode, then reconnect. It searches again by itself.',
      conditions: [NetworkCondition.offline],
      builder: (api) => StoreFinderExample(api: api),
    ),
  ]),
  ExampleSection('Recipes', [
    ExampleEntry(
      title: 'Infinite scroll',
      features: 'Pagination with a mutation',
      icon: Icons.view_agenda_outlined,
      tip: 'Scroll to the end. Fail the next request to see the retry.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.slowNetwork,
      ],
      builder: (api) => InfiniteScrollExample(api: api),
    ),
    ExampleEntry(
      title: 'Wishlist',
      features: 'Optimistic updates',
      icon: Icons.favorite_border_rounded,
      tip:
          'Fail the next request, then tap a heart. It fills, then rolls back.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.slowNetwork,
      ],
      builder: (api) => WishlistExample(api: api),
    ),
  ]),
];
