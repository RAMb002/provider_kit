# cubit_kit examples

A small shop app with one feature of [cubit_kit](../) per page.

```sh
flutter run
```

Pages that load data have a **Simulate** menu with only the network conditions their feature reacts to: going offline, a slow network, a failed request, or no results. **Reopen page** applies them to the first load. Each page has a network of its own, so a condition never carries over to another page.

| Page | Shows |
| --- | --- |
| Cart | `SourceCubit`, `StateBuilder.select` |
| Delivery options | `SourceBloc` |
| Catalog | `FutureCubit`, refresh, retry, empty data |
| Search | `debounceRun`, `invalidate` with `refresh` |
| Order tracking | `StreamCubit` |
| Top picks | A mixin on `AsyncCubit`, with `onInitialize` and `disposeWith` |
| Write a review | `mutation`, `StateBuilder.combine` |
| Browse by category | A single state object with a `futureTask`, `AsyncStateView` |
| Shopping list | `SourceBloc` with a `futureTask`, a `mutation`, and a `mutationGroup` |
| Support chat | `SourceBloc` with a `streamTask` and a `mutation` |
| Infinite scroll | Pagination with a mutation |
| Wishlist | Optimistic updates |

```
lib/
├── main.dart        Bloc.observer, and CubitKit.configure with error messages
├── examples/        One file per page: the Cubit or Bloc, and how the page uses it
│   ├── state/
│   ├── async/
│   ├── resources/
│   ├── bloc/
│   └── recipes/
├── app/             The app, the home screen, the pages, and the observers
├── data/            A fake shop API, its network conditions, and models
└── widgets/         The UI the examples share
```

Each page provides its Cubit or Bloc with a `BlocProvider`, which closes it with the page. The console prints every change of the Cubits, the Blocs, and their mutations.
