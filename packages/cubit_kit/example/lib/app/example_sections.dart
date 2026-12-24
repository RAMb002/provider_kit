import 'package:cubit_kit_example/app/example_entry.dart';
import 'package:cubit_kit_example/data/network_cubit.dart';
import 'package:cubit_kit_example/examples/async/catalog_example.dart';
import 'package:cubit_kit_example/examples/async/order_tracking_example.dart';
import 'package:cubit_kit_example/examples/async/product_search_example.dart';
import 'package:cubit_kit_example/examples/async/top_picks_example.dart';
import 'package:cubit_kit_example/examples/bloc/shopping_list_example.dart';
import 'package:cubit_kit_example/examples/bloc/support_chat_example.dart';
import 'package:cubit_kit_example/examples/recipes/infinite_scroll_example.dart';
import 'package:cubit_kit_example/examples/recipes/wishlist_example.dart';
import 'package:cubit_kit_example/examples/resources/category_browser_example.dart';
import 'package:cubit_kit_example/examples/resources/review_form_example.dart';
import 'package:cubit_kit_example/examples/state/cart_example.dart';
import 'package:cubit_kit_example/examples/state/delivery_options_example.dart';
import 'package:material_ui/material_ui.dart';

/// Every page of the example app, grouped like the README.
const List<ExampleSection> exampleSections = [
  ExampleSection('State', [
    ExampleEntry(
      title: 'Cart',
      features: 'SourceCubit · StateBuilder.select',
      icon: Icons.shopping_cart_outlined,
      tip: 'Only the row you change and the summary bar rebuild.',
      page: CartExample(),
    ),
    ExampleEntry(
      title: 'Delivery options',
      features: 'SourceBloc',
      icon: Icons.local_shipping_outlined,
      page: DeliveryOptionsExample(),
    ),
  ]),
  ExampleSection('Async state', [
    ExampleEntry(
      title: 'Catalog',
      features: 'FutureCubit · refresh · retry',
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
      features: 'debounceRun · invalidate · refresh',
      icon: Icons.search_rounded,
      tip: 'Type to search. The last results stay while the next ones load.',
      conditions: [
        NetworkCondition.slowNetwork,
        NetworkCondition.noResults,
        NetworkCondition.failNextRequest,
      ],
      page: ProductSearchExample(),
    ),
    ExampleEntry(
      title: 'Order tracking',
      features: 'StreamCubit',
      icon: Icons.inventory_2_outlined,
      tip: 'The order moves to its next step every two seconds.',
      conditions: [NetworkCondition.offline],
      page: OrderTrackingExample(),
    ),
    ExampleEntry(
      title: 'Top picks',
      features: 'Mixin on AsyncCubit · disposeWith',
      icon: Icons.auto_awesome_outlined,
      tip: 'Go offline and reopen the page, then reconnect. It reloads by itself.',
      conditions: [NetworkCondition.offline],
      page: TopPicksExample(),
    ),
  ]),
  ExampleSection('Resources', [
    ExampleEntry(
      title: 'Write a review',
      features: 'mutation · StateBuilder.combine',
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
      features: 'futureTask · AsyncStateView',
      icon: Icons.category_outlined,
      tip: 'With a slow network, the chips stay usable while a category loads.',
      conditions: [NetworkCondition.slowNetwork, NetworkCondition.noResults],
      page: CategoryBrowserExample(),
    ),
  ]),
  ExampleSection('Loading data in a Bloc', [
    ExampleEntry(
      title: 'Shopping list',
      features: 'futureTask · mutation · mutationGroup',
      icon: Icons.checklist_rounded,
      tip: 'Add, remove, and sort. A failed change leaves the list as it is.',
      conditions: [
        NetworkCondition.failNextRequest,
        NetworkCondition.slowNetwork,
      ],
      page: ShoppingListExample(),
    ),
    ExampleEntry(
      title: 'Support chat',
      features: 'streamTask · mutation',
      icon: Icons.chat_bubble_outline_rounded,
      tip: 'Send a message. The shop answers a second later.',
      conditions: [NetworkCondition.offline, NetworkCondition.slowNetwork],
      page: SupportChatExample(),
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
      features: 'Optimistic updates',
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
