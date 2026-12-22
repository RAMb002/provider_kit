# change_notifier_kit examples

A small shop app with one feature of [change_notifier_kit](../) per page.

```sh
flutter run
```

Pages that load data have a **Simulate** menu with only the network conditions their feature reacts to: going offline, a slow network, a failed request, or no results. **Reopen page** applies them to the first load. Each page has a network of its own, so a condition never carries over to another page.

| Page | Shows |
| --- | --- |
| Cart | `StateNotifier`, `StateBuilder.select` |
| Delivery options | `StateField` |
| Catalog | `FutureNotifier`, refresh, retry, empty data |
| Search | `debounceRun`, `rebuild`, `ExAsyncStateCacheMixin` |
| Order tracking | `StreamNotifier` |
| Top picks | A mixin on `AsyncNotifier`, with `onInitialize` |
| Write a review | `ResourceNotifier`, `stateField`, `mutation`, `StateBuilder.combine` |
| Browse by category | `StateNotifier` with `futureTask` |
| Store finder | `disposeWith`, a mixin on `AsyncTask`, `debounceRun` in a `State` |
| Infinite scroll | Pagination with a mutation |
| Wishlist | Optimistic updates |

```
lib/
├── main.dart        ChangeNotifierKit.configure with an observer and error messages
├── examples/        One file per page: the notifier, and how the page uses it
│   ├── state/
│   ├── async/
│   ├── resources/
│   └── recipes/
├── app/             The app, the home screen, and the pages with their conditions
├── data/            A fake shop API, its network conditions, and models
└── widgets/         The UI the examples share, with no state of its own
```

Each page creates its notifier in its `State` and disposes it with `disposeWith(this)`. The console prints every notifier's changes, through `DebugNotifierObserver`.
