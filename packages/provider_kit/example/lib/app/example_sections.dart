import 'package:material_ui/material_ui.dart';
import 'package:provider_kit_example/app/example_entry.dart';
import 'package:provider_kit_example/data/network_simulator.dart';
import 'package:provider_kit_example/examples/async/catalog_example.dart';
import 'package:provider_kit_example/examples/async/order_history_example.dart';
import 'package:provider_kit_example/examples/async/order_tracking_example.dart';
import 'package:provider_kit_example/examples/async/product_search_example.dart';
import 'package:provider_kit_example/examples/recipes/infinite_scroll_example.dart';
import 'package:provider_kit_example/examples/recipes/wishlist_example.dart';
import 'package:provider_kit_example/examples/resources/category_browser_example.dart';
import 'package:provider_kit_example/examples/resources/review_form_example.dart';
import 'package:provider_kit_example/examples/state/cart_example.dart';
import 'package:provider_kit_example/examples/state/checkout_example.dart';

/// Every page of the example app, grouped like the README.
const List<ExampleSection> exampleSections = [
  ExampleSection('State', [
    ExampleEntry(
      title: 'Cart',
      features: 'StateNotifier · context.source · .select',
      icon: Icons.shopping_cart_outlined,
      tip: 'Only the row you change and the summary bar rebuild.',
      page: CartExample(),
    ),
    ExampleEntry(
      title: 'Checkout',
      features: 'Several notifiers · StateField · .combine',
      icon: Icons.local_shipping_outlined,
      tip: 'The total follows both the cart and the delivery option.',
      page: CheckoutExample(),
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
      page: CatalogExample(),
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
      page: ProductSearchExample(),
    ),
    ExampleEntry(
      title: 'Order tracking',
      features: 'StreamNotifier',
      icon: Icons.inventory_2_outlined,
      tip: 'The order moves to its next step every two seconds.',
      conditions: [NetworkCondition.offline],
      page: OrderTrackingExample(),
    ),
    ExampleEntry(
      title: 'Order history',
      features: 'ChangeNotifierProxyProvider · rebuild',
      icon: Icons.receipt_long_outlined,
      tip: 'Switch the account. The orders load again for the new one.',
      conditions: [
        NetworkCondition.slowNetwork,
        NetworkCondition.failNextRequest,
      ],
      page: OrderHistoryExample(),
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
      page: ReviewFormExample(),
    ),
    ExampleEntry(
      title: 'Browse by category',
      features: 'StateNotifier · futureTask · AsyncStateView',
      icon: Icons.category_outlined,
      tip: 'With a slow network, the chips stay usable while a category loads.',
      conditions: [NetworkCondition.slowNetwork, NetworkCondition.noResults],
      page: CategoryBrowserExample(),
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
      page: InfiniteScrollExample(),
    ),
    ExampleEntry(
      title: 'Wishlist',
      features: 'Optimistic updates · mutationGroup',
      icon: Icons.favorite_border_rounded,
      tip: 'Fail the next request, then tap a heart. It fills, then empties.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.slowNetwork,
      ],
      page: WishlistExample(),
    ),
  ]),
];
