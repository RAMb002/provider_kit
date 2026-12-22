# state_widgets

[![pub package](https://img.shields.io/pub/v/state_widgets.svg)](https://pub.dev/packages/state_widgets)
[![License: BSD 2-Clause](https://img.shields.io/badge/License-BSD%202--Clause-blue.svg)](https://opensource.org/license/bsd-2-clause/)

**state_widgets** provides Flutter widgets for working with application state. Build UI from state, respond to state changes, and combine multiple state sources. It also makes handling asynchronous content straightforward, with dedicated loading, error, empty, and data presentations that can be configured once for your entire application.

## ✨ Features

- **State Widgets** — Build from state, listen to it, or both.
- **Select State Widgets** — Build from part of a notifier's state, or listen to it, and react only when that part changes.
- **Combined State Widgets** — Build from several notifiers at once by reading them with `.watch`.
- **Async State Widgets** — A builder or a listener for each case of `AsyncState`. Only the data builder is required.
- **Combined Async State Widgets** — Show several async notifiers as one, with one loading state, the first error, and one retry for all of them.
- **Notifiers from the Widget Tree** — Look a notifier up from the widget tree, and only the widget that shows it follows a swap.
- **App-wide Defaults** — Set the initial, loading, error, and empty widgets once, with localized messages, and override them for a screen.

## 📚 Contents

- [Getting started](#-getting-started)
- [State widgets](#state-widgets)
- [Async state widgets](#async-state-widgets)
- [NestedStateListener](#nestedstatelistener)
- [AsyncStateWidgetDefaults](#asyncstatewidgetdefaults)

---

## 🚀 Getting started

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  state_widgets: ^0.1.0
```

```dart
import 'package:state_widgets/state_widgets.dart';
```

These packages work with the widgets:

- [mutations](https://pub.dev/packages/mutations) — show the state of a `Mutation` with the state widgets, or react to it with `StateListener`.
- [change_notifier_kit](https://pub.dev/packages/change_notifier_kit) — use its notifiers with every widget.

Both implement `StateSource`, the interface the widgets work with: it holds the current `state` and reports each change to its subscribers. Any package or class of your own that implements `StateSource`, which this package exports, works with every state widget, and with every async widget when its state is an `AsyncState`.

`AsyncState`, the model the async widgets show, comes from [async_state](https://pub.dev/packages/async_state). Add it when your code uses `AsyncState` or its cases.

The examples below use notifiers such as `counterNotifier`, which holds an `int`, and `productsNotifier`, which holds an `AsyncState<List<Product>>`.

## State widgets

<!-- #region state-widgets -->

These widgets work with any notifier:

| Widget | Use it to |
| --- | --- |
| [`StateBuilder`](#statebuilder) | Build from the state, and rebuild when it changes. |
| [`StateListener`](#statelistener) | Run side effects, such as navigating, without rebuilding. |
| [`StateConsumer`](#stateconsumer) | Build and run side effects together. |
| [`.select`](#select-state-widgets) | Do the same with one part of the state. |
| [`.combine`](#combined-state-widgets) | Do the same with several notifiers. |
| [`WatchBuilder`](#watchbuilder) | Build from every notifier its builder reads with `.watch`. |

<!-- #endregion -->

### StateBuilder

`StateBuilder` builds from the state of a notifier, and rebuilds when it changes:

```dart
StateBuilder(
  source: (context) => counterNotifier,
  builder: (context, count, child) => Text('$count'),
);
```

`source` returns the notifier. It runs each time the widget builds, with the widget's own `context`, so it can also [look the notifier up from the widget tree](#notifiers-from-the-widget-tree).

`buildWhen` filters the changes that rebuild. By default, any change does:

```dart
StateBuilder(
  source: (context) => counterNotifier,
  buildWhen: (previous, current) => current.isEven,
  builder: (context, count, child) => Text('$count'),
);
```

> [!TIP]
> Pass a subtree that doesn't depend on the state as `child`. `builder` receives it, and it isn't rebuilt.

### StateListener

`StateListener` calls a listener when the state changes, for side effects such as navigating, or showing a snack bar or a dialog. Its `child` is never rebuilt:

```dart
StateListener(
  source: (context) => cartNotifier,
  listener: (context, items) => showMessage(context, '${items.length} items'),
  child: const CartPage(),
);
```

`listenWhen` filters the changes that call the listener. Set `callListenerOnInit` to also call it once with the initial state, after the first frame.

### StateConsumer

`StateConsumer` builds and listens at once. `buildWhen` and `listenWhen` filter each side independently:

```dart
StateConsumer(
  source: (context) => cartNotifier,
  listenWhen: (previous, current) => current.length > previous.length,
  listener: (context, items) => showMessage(context, 'Added to your cart'),
  builder: (context, items, child) => CartBadge(count: items.length),
);
```

### Select state widgets

`StateBuilder`, `StateListener`, and `StateConsumer` each have a `.select` version for part of a notifier's state. `selector` returns that part, and the widget reacts only when it changes:

```dart
StateBuilder.select(
  source: (context) => productsNotifier,
  selector: (state) => state.filters,
  builder: (context, filters, child) => FilterBar(filters: filters),
);
```

`builder`, `listener`, `buildWhen`, and `listenWhen` receive the selected value:

```dart
StateListener.select(
  source: (context) => checkoutNotifier,
  selector: (state) => state.isPaid,
  listener: (context, isPaid) {
    if (isPaid) Navigator.of(context).pushNamed('/receipt');
  },
  child: const CheckoutPage(),
);
```

> [!NOTE]
> The selected values are compared with `==`. Return a field, a record, or a class with value equality: a new list never equals the previous one, so the widget would react to every change.

### Combined state widgets

`StateBuilder`, `StateListener`, and `StateConsumer` each have a `.combine` version for several notifiers.

<p>
  <img
    src="https://github.com/user-attachments/assets/f67ebb34-9435-4c43-9ed1-6c2e93df631a"
    width="338"
    height="270"
    alt="Combined State Widgets Demo"
  />
</p>

The `source` callback reads the notifiers through `.watch`, and returns them together, for example as a record:

```dart
StateBuilder.combine(
  source: (context) => (user: userNotifier.watch, cart: cartNotifier.watch),
  builder: (context, state, child) =>
      Text('${state.user.name}: ${state.cart.length} items'),
);
```

The widget follows every notifier the callback reads, and runs the callback again when one of them changes.

> [!NOTE]
> Without `buildWhen` or `listenWhen`, a `.combine` widget reacts only when the returned value changes. Return a record or a class with value equality: a new list never equals the previous one, so the widget would react to every change.

### WatchBuilder

`WatchBuilder` rebuilds whenever any notifier read through `.watch` in its builder changes:

```dart
WatchBuilder(
  builder: (context, child) {
    final User user = userNotifier.watch;
    final List<Item> cart = cartNotifier.watch;

    return Text('${user.name}: ${cart.length} items');
  },
);
```

> [!TIP]
> To rebuild only when a combined value changes, or to listen as well, use the [combined state widgets](#combined-state-widgets).

### Notifiers from the widget tree

Because `source` receives the widget's own `context`, it can look the notifier up from the widget tree, for example from an `InheritedWidget` of your own:

```dart
StateBuilder(
  source: (context) => CartScope.of(context).cart,
  builder: (context, items, child) => CartBadge(count: items.length),
);
```

Only this widget depends on the lookup. When the tree provides a different notifier, the widget moves to it, and its parent doesn't rebuild. Every widget works this way, including `.select`, `.combine`, and the async widgets.

The `.combine` callback receives the context too. It also runs when a notifier it reads changes, outside the widget's build, so use a lookup that works there, such as the `of` method of an `InheritedWidget`:

```dart
StateBuilder.combine(
  source: (context) => (
    user: userNotifier.watch,
    cart: CartScope.of(context).cart.watch,
  ),
  builder: (context, state, child) =>
      Text('${state.user.name}: ${state.cart.length} items'),
);
```

> [!NOTE]
> Return a notifier that already exists. One created inside `source` would be a new one on every build.

## Async state widgets

<!-- #region async-state-widgets -->

The async widgets take a notifier that holds an `AsyncState`, and show each of its states.

<p>
  <img
    src="https://github.com/user-attachments/assets/0a8736e6-56c3-4c8d-9774-5a67a9954396"
    width="325.5"
    height="262.5"
    alt="Async State Widgets Demo"
  />
</p>

Each state has a builder and a listener:

| State | Builder | Listener | App-wide default |
| --- | --- | --- | :---: |
| `AsyncInitial` | `initialBuilder` | `onInitial` | ✅ |
| `AsyncLoading` | `loadingBuilder` | `onLoading` | ✅ |
| `AsyncError` | `errorBuilder` | `onError` | ✅ |
| `AsyncData` | `dataBuilder` | `onData` | — |
| [Empty data](#empty-data) | `emptyBuilder` | `onEmpty` | ✅ |

Only `dataBuilder` is required. A state without a builder of its own shows the app's default widget.

<!-- #endregion -->

### Default widgets

<!-- #region default-widgets -->

Most screens show the same loading indicator, error message, and empty view. Set them once with `AsyncStateWidgetDefaults`, above your app:

```dart
AsyncStateWidgetDefaults(
  loadingBuilder: (context, details, isSliver) =>
      AppLoader(message: details.message, progress: details.progress),
  errorBuilder: (context, details, isSliver) =>
      AppError(message: details.message, onRetry: details.onRetry),
  emptyBuilder: (context, onReload, isSliver) =>
      AppEmpty(onReload: onReload),
  child: const MyApp(),
);
```

<!-- #endregion -->

Every builder is optional. `isSliver` is `true` when the async widget is a [sliver](#slivers). For every state but data, an async widget shows:

1. Its own builder, when it has one.
2. Otherwise, the default builder of the nearest `AsyncStateWidgetDefaults`.
3. Otherwise, a built-in widget.

The built-in widgets are centered and use the app's theme:

| State | Built-in widget |
| --- | --- |
| Initial | Nothing |
| Loading | A `CircularProgressIndicator`, with the loading message below it when there is one |
| Error | An error icon, the error's message ("Something went wrong" when it's blank), and a **Retry** button when the error can be retried |
| Empty data | An empty icon, "No data found", and a **Reload** button when the notifier can be reloaded |

Their messages go through the `messageResolver`. Their own text, such as the button labels, is in English: to translate it, set your own builders.

> [!TIP]
> To change the defaults for one screen, translate their messages, or show them in a widget of your own, see [AsyncStateWidgetDefaults](#asyncstatewidgetdefaults).

### AsyncStateBuilder

`AsyncStateBuilder` builds the current state. With only `dataBuilder`, the other states show the default widgets:

```dart
AsyncStateBuilder(
  source: (context) => productsNotifier,
  dataBuilder: (context, products, child) => ProductList(products),
);
```

A builder of its own replaces the default for that widget:

```dart
AsyncStateBuilder(
  source: (context) => productsNotifier,
  loadingBuilder: (context, details) => const ProductsSkeleton(),
  errorBuilder: (context, details) =>
      ErrorMessage(details.message, onRetry: details.onRetry),
  emptyBuilder: (context, onReload) => NoProducts(onReload: onReload),
  dataBuilder: (context, products, child) => ProductList(products),
);
```

The loading and error builders receive details about the state:

| Details | Holds |
| --- | --- |
| `LoadingStateDetails` | The `message` and `progress` of the loading state. |
| `ErrorStateDetails` | The `message` and `code` to show, the full `errorInfo`, the original `error` and `stackTrace`, and `onRetry`. |

Messages are resolved first. See [Localized messages](#localized-messages).

### AsyncStateListener

`AsyncStateListener` calls the listener of each state, for side effects:

```dart
AsyncStateListener(
  source: (context) => ordersNotifier,
  onError: (context, details) => showMessage(context, details.message),
  onEmpty: (context, onReload) => showMessage(context, 'No orders yet'),
  onData: (context, orders) => showMessage(context, 'Orders loaded'),
  child: const OrdersPage(),
);
```

Every listener is optional: `onInitial`, `onLoading`, `onData`, `onError`, and `onEmpty`. Without `onEmpty`, `onData` receives empty data.

### AsyncStateConsumer

`AsyncStateConsumer` takes the builders and the listeners together:

```dart
AsyncStateConsumer(
  source: (context) => profileNotifier,
  onError: (context, details) => showMessage(context, details.message),
  dataBuilder: (context, profile, child) => ProfileView(profile),
);
```

### AsyncStateView

`AsyncStateView` builds an `AsyncState` you already have, and subscribes to nothing. Use it for an `AsyncState` that's part of a larger state:

```dart
StateBuilder(
  source: (context) => searchNotifier,
  builder: (context, search, child) => Column(
    children: [
      SearchField(query: search.query),
      Expanded(
        child: AsyncStateView(
          state: search.results,
          operations: searchNotifier.resultsTask,
          dataBuilder: (context, results, child) => ResultList(results),
        ),
      ),
    ],
  ),
);
```

`AsyncStateView` has no notifier of its own, so give it the `operations` that load its state, such as its task or an async notifier. The empty widget then reloads them, and so does the error widget when the error has no `onRetry` of its own. Expose a task as `AsyncOperations` to let the view reload it, but not publish states or dispose it: `AsyncOperations get resultsTask => _resultsTask;`.

### Combined async state widgets

`.combine` async widgets show several notifiers as one:

```dart
AsyncStateBuilder.combine(
  source: (context) => (
    movies: moviesNotifier.watch,
    profile: profileNotifier.watch,
  ),
  dataBuilder: (context, state, child) => Dashboard(
    movies: state.movies.data,
    profile: state.profile.data,
  ),
);
```

The notifiers are taken in the order they're read, and combined with the priority of async_state's `combine`:

**`AsyncError` → `AsyncInitial` → `AsyncLoading` → `AsyncData`**

1. **Error**, when any notifier is in error. The first one supplies the details, and the retry callback retries every notifier in error.
2. **Initial**, when any notifier is initial.
3. **Loading**, when any notifier is loading. The first one supplies the message, and the progress is the average of the progress values given.
4. **Data**, when every notifier has data. `dataBuilder` and `onData` receive the value the `source` callback returned, so `.data` is safe to read on each of its states.

The widget reacts only when what it shows changes. For example, while two notifiers are loading, a new message from the second one changes nothing.

#### Selecting and combining

Every notifier read through `.watch` must hold an `AsyncState`, so its loading and errors are never missed. Otherwise, the widget throws on its first build.

To select part of the data, map it with `mapData`. The widget rebuilds only when that part changes:

```dart
AsyncStateBuilder.combine(
  source: (context) => postNotifier.watch.mapData((post) => post.likes),
  dataBuilder: (context, likes, child) => LikeCount(likes.data),
);
```

To combine an async notifier with other notifiers, such as a filter, read them all with `StateBuilder.combine`, and show the `AsyncState` with `AsyncStateView`:

```dart
StateBuilder.combine(
  source: (context) => (
    products: productsNotifier.watch,
    filters: filtersNotifier.watch,
  ),
  builder: (context, value, child) => AsyncStateView(
    state: value.products,
    operations: productsNotifier,
    dataBuilder: (context, products, child) =>
        ProductList(filterProducts(products, value.filters)),
  ),
);
```

`AsyncStateView` checks the state it's given, so `dataBuilder` runs only once the products have data. To wait for several `AsyncState` values, such as one inside a larger state, combine them with async_state's `combine` first: `AsyncStateView(state: (userState, productsState).combine(), ...)`.

### Empty data

An empty `Iterable` or `Map` is empty data. When there is an empty builder, the widget's or the default one, it shows instead of `dataBuilder`. Likewise, `onEmpty` is called instead of `onData`:

```dart
AsyncStateBuilder(
  source: (context) => ordersNotifier,
  emptyBuilder: (context, onReload) => NoOrders(onReload: onReload),
  dataBuilder: (context, orders, child) => OrderList(orders),
);
```

`onReload` rebuilds the notifier when it implements `AsyncOperations`, or `AsyncStateView.operations`. Otherwise, it's `null`, so the UI can hide its button.

It rebuilds rather than refreshes: a refresh keeps the current data on screen, but here that data is the empty data, so the screen wouldn't change. A rebuild shows the loading state, then the new data, the empty widget again, or the error if it fails. A `refresh()` override doesn't run from the empty widget. Pull to refresh still calls `refresh()`.

Set `handleEmpty` to `false` to send empty data to `dataBuilder` and `onData` instead of an empty widget. A `.combine` widget treats its data as empty when any of its notifiers has empty data, and reloads each of those notifiers.

#### Custom empty data

When the data is a type of your own, such as a catalog that holds its products and filters, give `emptyWhen` to decide when it's empty:

```dart
AsyncStateBuilder(
  source: (context) => catalogNotifier,
  emptyWhen: (catalog) => catalog.products.isEmpty,
  dataBuilder: (context, catalog, child) {
    if (catalog.filtered.isEmpty) return const NoMatchingProducts();
    return ProductList(catalog.filtered);
  },
);
```

It replaces the default rule, so it can also keep an empty list as data: `emptyWhen: (orders) => false`. `AsyncStateBuilder`, `AsyncStateListener`, `AsyncStateConsumer`, and `AsyncStateView` take it. A `.combine` widget keeps the default rule for each of its notifiers.

### Retry

`ErrorStateDetails.onRetry` reloads the data:

1. An error's own `onRetry` comes first. Errors published by async_state's tasks always carry one.
2. Otherwise, it rebuilds the notifier when it implements `AsyncOperations`, such as a notifier that forwards them to its task.
3. Otherwise, it's `null`, so the UI can hide its retry button.

A `.combine` widget retries every notifier in error. `AsyncStateView` has no notifier, so it rebuilds its `operations` in step 2.

### Slivers

Set `isSliver` when the widget sits in a `CustomScrollView`. The default builders receive it, and the built-in widgets fill the remaining space of the scroll view:

```dart
CustomScrollView(
  slivers: [
    AsyncStateBuilder(
      source: (context) => productsNotifier,
      isSliver: true,
      dataBuilder: (context, products, child) => ProductSliverList(products),
    ),
  ],
);
```

## NestedStateListener

`NestedStateListener` nests several listeners around one child, without the indentation of wrapping each one in the next. It accepts every listener of this package: `StateListener`, `AsyncStateListener`, and their `.combine` versions:

```dart
NestedStateListener(
  listeners: [
    StateListener(
      source: (context) => userNotifier,
      listener: (context, user) => showMessage(context, 'Hi ${user.name}'),
    ),
    AsyncStateListener(
      source: (context) => ordersNotifier,
      onError: (context, details) => showMessage(context, details.message),
    ),
    AsyncStateListener.combine(
      source: (context) => (
        movies: moviesNotifier.watch,
        profile: profileNotifier.watch,
      ),
      onError: (context, details) => showMessage(context, details.message),
    ),
  ],
  child: const HomePage(),
);
```

The first listener in `listeners` is the outermost.

## AsyncStateWidgetDefaults

Beyond setting the app's [default widgets](#default-widgets), `AsyncStateWidgetDefaults` can change them for part of the app, resolve the messages they show, and let your own widgets show them.

### Overriding the defaults

`AsyncStateWidgetDefaults.override` changes some defaults for a screen or a route, and keeps the others:

```dart
AsyncStateWidgetDefaults.override(
  context: context,
  loadingBuilder: (context, details, isSliver) => const ProfileSkeleton(),
  child: const ProfileScreen(),
);
```

### Localized messages

Loading and error messages can be text or localization keys. `messageResolver` turns them into display text before any builder or listener receives them:

```dart
AsyncStateWidgetDefaults(
  messageResolver: (context, message) => message.tr(),
  child: const MyApp(),
);
```

A resolver returns `null` for a message it doesn't handle. The resolver of an override is tried first, then those of its ancestors. A message that no resolver handles is used as it is. The state itself is never changed.

Builders and listeners receive resolved messages. To resolve a message elsewhere, use `context.resolveMessage(message)`.

### Default widgets anywhere

The `BuildContext` getters return the app's default builders, to show a default widget in a screen of your own:

```dart
if (isSaving) {
  return context.loadingStateWidget(
    context,
    const LoadingStateDetails(message: 'Saving...'),
    false,
  );
}
```

`initialStateWidget`, `loadingStateWidget`, `errorStateWidget`, and `emptyStateWidget` return the builders of the nearest `AsyncStateWidgetDefaults`. Without one, they return the built-in widgets.

---

### 🛠 Features & Bug Reports

Have a feature request or found a bug? Open an issue in the
[GitHub Issue Tracker](https://github.com/RAMb002/provider_kit/issues).

### 🤝 Contributing

Contributions are welcome. You can open an issue or submit a pull request to
fix bugs, add features, or improve the documentation.

Please make sure your changes are tested and follow the existing project
conventions.
