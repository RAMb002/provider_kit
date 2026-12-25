<p align="center">
  <img src="../../assets/banners/state_widgets.png"
   width="100%"
   alt="state_widgets"
   style="border-radius: 16px;"
   />
</p>

<p align="center">
  <a href="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml"><img src="https://github.com/RAMb002/provider_kit/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://app.codecov.io/gh/RAMb002/provider_kit?flags%5B0%5D=state_widgets"><img src="https://codecov.io/gh/RAMb002/provider_kit/branch/main/graph/badge.svg?flag=state_widgets" alt="codecov"></a>
  <a href="https://opensource.org/license/bsd-2-clause/"><img src="https://img.shields.io/badge/License-BSD%202--Clause-blue.svg" alt="License: BSD 2-Clause"></a>
</p>

**state_widgets** is a Flutter package of widgets for building UI from application state and responding to its changes. It provides builders, listeners, and consumers for plain state, dedicated widgets for asynchronous data with loading, error, empty, and data presentations, and app-wide default widgets that are configured once. The widgets work with any state source, including notifiers, mutations, and your own classes.

## Features

- **State Widgets** — Build UI from state, perform side effects when it changes, or both.
- **Select State Widgets** — React only when a selected part of the state changes.
- **Combined State Widgets** — Combine several notifiers into a single, typed state.
- **Async State Widgets** — Show the initial, loading, error, empty, and data states of asynchronous data. Only the data builder is required.
- **Combined Async State Widgets** — Show several async notifiers as one, with a single loading state, the first error, and one retry for all of them.
- **Widget Tree Lookups** — Resolve a notifier from the widget tree, and follow it when it is replaced.
- **App-wide Defaults** — Configure the loading, error, and empty widgets once, with localized messages and scoped overrides.

## Contents

- [Getting started](#getting-started)
- [State widgets](#state-widgets)
  - [Select state widgets](#select-state-widgets)
  - [Combined state widgets](#combined-state-widgets)
  - [WatchBuilder](#watchbuilder)
- [Async state widgets](#async-state-widgets)
  - [Default widgets](#default-widgets)
  - [Combined async state widgets](#combined-async-state-widgets)
  - [Empty data](#empty-data)
- [NestedStateListener](#nestedstatelistener)
- [AsyncStateWidgetDefaults](#asyncstatewidgetdefaults)

---

## Getting started

Add it to your `pubspec.yaml`:

```yaml
dependencies:
  state_widgets: ^0.1.0
```

```dart
import 'package:state_widgets/state_widgets.dart';
```

### State sources

The widgets work with any `StateSource`: an object that holds a current `state` and notifies its subscribers when it changes. `StateSource` is exported by this package, so your own classes can implement it too.

The following packages provide state sources that work with every widget:

- [change_notifier_kit](https://pub.dev/packages/change_notifier_kit) — notifiers built on Flutter's `ChangeNotifier`.
- [mutations](https://pub.dev/packages/mutations) — `Mutation`, for operations such as signing in or submitting a form.

The async widgets show an `AsyncState` from [async_state](https://pub.dev/packages/async_state). Add it to your dependencies when your code uses `AsyncState` directly.

The examples below use notifiers such as `counterNotifier`, which holds an `int`, and `productsNotifier`, which holds an `AsyncState<List<Product>>`.

## State widgets

<p>
  <img
    src="https://github.com/user-attachments/assets/e5a1b3d2-6e95-4bcf-aa31-b88a5dd10046"
    width="354"
    height="240"
    alt="State Widgets Demo"
  />
</p>

<!-- #region state-widgets -->

State widgets build UI from the state of a notifier and respond to its changes. There are three state widgets:

- [`StateBuilder`](#statebuilder) — rebuilds the UI when the state changes.
- [`StateListener`](#statelistener) — listens for state changes and performs side effects.
- [`StateConsumer`](#stateconsumer) — combines listening and rebuilding in one widget.

Each widget also has a [`.select`](#select-state-widgets) constructor for observing part of the state, and a [`.combine`](#combined-state-widgets) constructor for combining several notifiers. [`WatchBuilder`](#watchbuilder) rebuilds from every notifier read inside its builder.

<!-- #endregion -->

### StateBuilder

`StateBuilder` rebuilds the UI when the state of a notifier changes.

```dart
StateBuilder(
  source: (context) => counterNotifier,
  buildWhen: (previous, current) => current.isEven, // Optional
  builder: (context, count, child) => Text('$count'),
);
```

`source` returns the notifier. It runs each time the widget builds, with the widget's own `context`, so it can also [resolve the notifier from the widget tree](#notifiers-from-the-widget-tree).

`buildWhen` decides which changes rebuild the widget. When it is omitted, the widget rebuilds whenever the new state differs from the previous one.

> **Tip:** Pass a subtree that does not depend on the state as `child`. It is passed to `builder` and is not rebuilt.

### StateListener

`StateListener` listens for state changes and performs side effects, such as navigating or showing a dialog, without rebuilding its child.

```dart
StateListener(
  source: (context) => cartNotifier,
  listenWhen: (previous, current) => current.length > previous.length, // Optional
  callListenerOnInit: false, // Default, optional
  listener: (context, items) => showMessage(context, 'Added to your cart'),
  child: const CartPage(),
);
```

`listenWhen` decides which changes call the listener, with the same default. Set `callListenerOnInit` to `true` to also call the listener once with the initial state, after the first frame.

### StateConsumer

`StateConsumer` combines `StateListener` and `StateBuilder`, so you can perform side effects and rebuild the UI from the same notifier. `buildWhen` and `listenWhen` filter each side independently.

```dart
StateConsumer(
  source: (context) => cartNotifier,
  listenWhen: (previous, current) => current.length > previous.length,
  listener: (context, items) => showMessage(context, 'Added to your cart'),
  builder: (context, items, child) => CartBadge(count: items.length),
);
```

### Select state widgets

The `.select` constructors observe a single part of the state. `selector` returns that part, and the widget reacts only when it changes.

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

> **Note:** Selected values are compared with `==`. Return a single value, a record, or a class with value equality. A new list never equals the previous one, so the widget would react to every change.

### Combined state widgets

The `.combine` constructors combine several notifiers into a single, typed state. They are available on `StateBuilder`, `StateListener`, and `StateConsumer`.

<p>
  <img
    src="https://github.com/user-attachments/assets/f67ebb34-9435-4c43-9ed1-6c2e93df631a"
    width="338"
    height="270"
    alt="Combined State Widgets Demo"
  />
</p>

The `source` callback reads each notifier through `.watch` and returns them together. It can return any Dart type, including records, lists, and your own classes.

```dart
StateBuilder.combine(
  source: (context) => (user: userNotifier.watch, cart: cartNotifier.watch),
  builder: (context, state, child) =>
      Text('${state.user.name}: ${state.cart.length} items'),
);
```

The widget subscribes to every notifier read through `.watch`, and runs the callback again when one of them changes. Without `buildWhen` or `listenWhen`, it reacts only when the returned value changes.

> **Note:** Return a record or a class with value equality. A new list never equals the previous one, so the widget would react to every change.

### WatchBuilder

`WatchBuilder` rebuilds the UI whenever a notifier read through `.watch` inside its builder changes.

```dart
WatchBuilder(
  builder: (context, child) {
    final User user = userNotifier.watch;
    final List<Item> cart = cartNotifier.watch;

    return Text('${user.name}: ${cart.length} items');
  },
);
```

> **Tip:** To rebuild only when a combined value changes, or to listen for changes as well, use the [combined state widgets](#combined-state-widgets).

### Notifiers from the widget tree

The `source` callback receives the widget's own `context`, so it can resolve the notifier from the widget tree, for example through your own `InheritedWidget`:

```dart
StateBuilder(
  source: (context) => CartScope.of(context).cart,
  builder: (context, items, child) => CartBadge(count: items.length),
);
```

Only this widget depends on the lookup. When the widget tree provides a different notifier, the widget follows it without rebuilding its parent. This applies to every widget, including `.select`, `.combine`, and the async widgets.

The `.combine` callback also runs outside the widget's build, when a notifier it reads changes. Use a lookup that works there, such as the `of` method of an `InheritedWidget`:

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

> **Important:** Return a notifier that already exists. A notifier created inside `source` would be recreated on every build.

---

## Async state widgets

<!-- #region async-state-widgets -->

Async state widgets work with notifiers that hold an `AsyncState`, and show a dedicated UI for each of its states.

<p>
  <img
    src="https://github.com/user-attachments/assets/0a8736e6-56c3-4c8d-9774-5a67a9954396"
    width="325.5"
    height="262.5"
    alt="Async State Widgets Demo"
  />
</p>

There are three async state widgets:

- `AsyncStateBuilder` — builds the UI for the current state.
- `AsyncStateListener` — performs side effects when a state is reached.
- `AsyncStateConsumer` — combines listening and building in one widget.

Each state has its own builder, and only `dataBuilder` is required. The other states show the app's default widgets.

<!-- #endregion -->

### Default widgets

<!-- #region default-widgets -->

Most screens show the same loading indicator, error message, and empty view. `AsyncStateWidgetDefaults` configures these widgets once for the whole app. Place it above your app:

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

Every builder is optional. `isSliver` is `true` when the async widget is a [sliver](#slivers). For every state except data, an async widget shows:

1. The builder you pass to the widget.
2. Otherwise, the default builder of the nearest `AsyncStateWidgetDefaults`.
3. Otherwise, a built-in widget.

The built-in widgets are centered and follow the app's theme:

| State | Built-in widget |
| --- | --- |
| Initial | Nothing |
| Loading | A `CircularProgressIndicator`, with the loading message below it when there is one |
| Error | An error icon, the error's message ("Something went wrong" when it is blank), and a **Retry** button when the error can be retried |
| Empty data | An empty icon, "No data found", and a **Reload** button when the notifier can be reloaded |

Their messages are resolved through the [`messageResolver`](#localized-messages). Other text, such as the button labels, is in English. To translate it, provide your own builders.

### AsyncStateBuilder

`AsyncStateBuilder` builds the UI for the current state of an async notifier. When only `dataBuilder` is provided, the other states show the default widgets.

```dart
AsyncStateBuilder(
  source: (context) => productsNotifier,
  dataBuilder: (context, products, child) => ProductList(products),
);
```

Provide a builder for a state to replace its default widget:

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

- `LoadingStateDetails` — the `message` and `progress` of the loading state.
- `ErrorStateDetails` — the `message` and `code` to show, the full `errorInfo`, the original `error` and `stackTrace`, and the `onRetry` callback.

Messages are resolved before the builders receive them. See [Localized messages](#localized-messages).

### AsyncStateListener

`AsyncStateListener` performs side effects when the notifier reaches a specific state.

```dart
AsyncStateListener(
  source: (context) => ordersNotifier,
  onError: (context, details) => showMessage(context, details.message),
  onEmpty: (context, onReload) => showMessage(context, 'No orders yet'),
  onData: (context, orders) => showMessage(context, 'Orders loaded'),
  child: const OrdersPage(),
);
```

Every listener is optional: `onInitial`, `onLoading`, `onData`, `onError`, and `onEmpty`. Without `onEmpty`, empty data is passed to `onData`.

### AsyncStateConsumer

`AsyncStateConsumer` combines `AsyncStateListener` and `AsyncStateBuilder`, and accepts both their builders and their listeners.

```dart
AsyncStateConsumer(
  source: (context) => profileNotifier,
  onError: (context, details) => showMessage(context, details.message),
  dataBuilder: (context, profile, child) => ProfileView(profile),
);
```

### AsyncStateView

`AsyncStateView` builds an `AsyncState` value directly, without subscribing to a notifier. Use it for an `AsyncState` that is part of a larger state:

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

Because `AsyncStateView` has no notifier, pass it the `operations` that load its state, such as its task or an async notifier. The empty widget reloads them, and so does the error widget when the error has no `onRetry`.

To let a view reload a task without being able to publish states or dispose it, expose the task as `AsyncOperations`:

```dart
AsyncOperations get resultsTask => _resultsTask;
```

### Combined async state widgets

The `.combine` constructors combine the `AsyncState` of several notifiers and treat them as a single state. They are available on `AsyncStateBuilder`, `AsyncStateListener`, and `AsyncStateConsumer`.

<p>
  <img
    src="https://github.com/user-attachments/assets/2cdc892c-190c-4c7d-b61f-2d181ee63b63"
    width="630"
    height="240"
    alt="Combined Async State Widgets Demo"
  />
</p>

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

#### Combined state priority

The notifiers are taken in the order they are read, and combined with the following priority:

**`AsyncError` → `AsyncInitial` → `AsyncLoading` → `AsyncData`**

- **AsyncError:** Used when any notifier is in an error state. The first error provides the details, and its retry callback retries every notifier in error.
- **AsyncInitial:** Used when there are no errors and at least one notifier is in its initial state.
- **AsyncLoading:** Used when no higher-priority state exists and at least one notifier is loading. The first loading state provides the message, and the progress is the average of the available progress values.
- **AsyncData:** Used only when every notifier has data. `dataBuilder` and `onData` receive the value returned by `source`, so reading `.data` on each of its states is safe.

The widget reacts only when the combined state changes. For example, while two notifiers are loading, a new loading message from the second one has no effect.

#### Selecting and combining

Every notifier read through `.watch` must hold an `AsyncState`, so that its loading and error states are never missed. Otherwise, the widget throws on its first build.

To observe part of the data, map it with `mapData`. The widget rebuilds only when that part changes:

```dart
AsyncStateBuilder.combine(
  source: (context) => postNotifier.watch.mapData((post) => post.likes),
  dataBuilder: (context, likes, child) => LikeCount(likes.data),
);
```

To combine an async notifier with other notifiers, such as a filter, read them with `StateBuilder.combine` and show the `AsyncState` with `AsyncStateView`:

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

`AsyncStateView` checks the state it receives, so `dataBuilder` runs only after the products have data. To wait for several `AsyncState` values, such as those inside a larger state, combine them first with the `combine` method of async_state: `AsyncStateView(state: (userState, productsState).combine(), ...)`.

### Empty data

An empty `Iterable` or `Map` is treated as empty data. The empty widget is then shown instead of `dataBuilder`, and `onEmpty`, when provided, is called instead of `onData`.

```dart
AsyncStateBuilder(
  source: (context) => ordersNotifier,
  emptyBuilder: (context, onReload) => NoOrders(onReload: onReload),
  dataBuilder: (context, orders, child) => OrderList(orders),
);
```

`onReload` rebuilds the notifier when it implements `AsyncOperations`, or the `operations` of an `AsyncStateView`. Otherwise, it is `null`, so the UI can hide its reload button.

The empty widget rebuilds rather than refreshes. A refresh keeps the current data visible while loading, and here that data is empty, so the screen would not change. A rebuild shows the loading state, followed by the new data, the empty widget, or an error. For this reason, an override of `refresh()` does not run from the empty widget, while pull to refresh still calls `refresh()`.

Set `handleEmpty` to `false` to pass empty data to `dataBuilder` and `onData`. A `.combine` widget treats its data as empty when any of its notifiers has empty data, and reloads each of those notifiers.

#### Custom empty data

When the data is your own type, such as a catalog that holds its products and filters, use `emptyWhen` to decide when it is empty:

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

`emptyWhen` replaces the default rule, so it can also keep an empty list as data: `emptyWhen: (orders) => false`. It is available on `AsyncStateBuilder`, `AsyncStateListener`, `AsyncStateConsumer`, and `AsyncStateView`. The `.combine` constructors keep the default rule for each notifier.

### Retry

`ErrorStateDetails.onRetry` reloads the data, in this order of precedence:

1. The `onRetry` of the error. Errors published by the tasks of async_state always provide one.
2. Otherwise, a refresh of the notifier when it implements `AsyncOperations`, such as a notifier that forwards them to its task.
3. Otherwise, `null`, so the UI can hide its retry button.

A `.combine` widget retries every notifier in error. `AsyncStateView` has no notifier, so step 2 refreshes its `operations`.

### Slivers

Set `isSliver` to `true` when the widget is placed in a `CustomScrollView`. The default builders receive this value, and the built-in widgets fill the remaining space of the scroll view:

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

---

## NestedStateListener

`NestedStateListener` combines multiple state listeners under a single widget, without manually nesting them. It accepts every listener of this package, including the `.select` and `.combine` constructors.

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

In addition to configuring the app's [default widgets](#default-widgets), `AsyncStateWidgetDefaults` can override them for part of the app, resolve the messages they show, and make them available to your own widgets.

### Scoped overrides

Use `AsyncStateWidgetDefaults.override` to customize specific default widgets for a subtree, such as a screen or a route. Unspecified builders inherit their parent's configuration.

```dart
AsyncStateWidgetDefaults.override(
  context: context,
  loadingBuilder: (context, details, isSliver) => const ProfileSkeleton(),
  child: const ProfileScreen(),
);
```

### Localized messages

Loading and error messages can be plain text or localization keys. `messageResolver` converts them into display text before any builder or listener receives them:

```dart
AsyncStateWidgetDefaults(
  messageResolver: (context, message) => message.tr(),
  child: const MyApp(),
);
```

A resolver returns `null` for a message it does not handle. The resolver of an override is tried first, followed by those of its ancestors. A message that no resolver handles is used as it is, and the state itself is never changed.

Builders and listeners always receive resolved messages. To resolve a message elsewhere, use `context.resolveMessage(message)`.

### Default widgets anywhere

The `BuildContext` getters return the app's default builders, so your own screens can show a default widget:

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

### Connect with Me

Stay updated and reach out for collaborations!

**Website:** [Ram Prasanth](https://ramprasanth.web.app/)

[![Buy Me a Coffee](https://www.buymeacoffee.com/assets/img/guidelines/download-assets-sm-3.svg)](https://buymeacoffee.com/ramprasanth)
