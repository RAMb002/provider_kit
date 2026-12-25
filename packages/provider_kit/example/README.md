# provider_kit examples

A small shop app with one feature of [provider_kit](../) per page.

```sh
flutter run
```

Pages that load data have a **Simulate** menu with only the network conditions their feature reacts to: going offline, a slow network, a failed request, or no results. **Reopen page** applies them to the first load. Each page has its own simulated network, so a condition never carries over to another page.

| Page | Shows |
| --- | --- |
| Cart | `StateNotifier`, `context.source`, `StateBuilder.select` |
| Checkout | Several provided notifiers, `StateField`, `StateBuilder.combine` |
| Catalog | `FutureNotifier`, refresh, retry, empty data |
| Search | `debounceRun`, `rebuild`, `ExAsyncStateCacheMixin` |
| Order tracking | `StreamNotifier` |
| Order history | A notifier that depends on another one, with `ChangeNotifierProxyProvider` |
| Write a review | `ResourceNotifier`, `stateField`, `mutation`, `StateBuilder.combine` |
| Browse by category | `StateNotifier` with `futureTask`, `AsyncStateView` |
| Infinite scroll | Pagination with a mutation |
| Wishlist | Optimistic updates, with a `mutationGroup` |

```
lib/
├── main.dart        ProviderKit.configure with an observer and error messages
├── examples/        One file per page: the notifier, and how the page uses it
│   ├── state/
│   ├── async/
│   ├── resources/
│   └── recipes/
├── app/             The app, the home screen, and the pages with their conditions
├── data/            A fake shop API, its network conditions, and models
└── widgets/         The UI that the examples share
```

Each page provides its notifier with a `ChangeNotifierProvider`, which also disposes it. The console prints every notifier's changes, through `DebugNotifierObserver`.

For more pages, such as mixins that add a feature to every async notifier, see the [change_notifier_kit examples](../../change_notifier_kit/example).
