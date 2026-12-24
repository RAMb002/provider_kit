## 0.1.0

- Add `SourceCubit` and `SourceBloc`, a `Cubit` and a `Bloc` that the state
  widgets can listen to, and `BlocSourceMixin` for classes that extend
  another base class.
- Add `FutureCubit` and `StreamCubit`, which load their `AsyncState` from
  `build`, and their shared base `AsyncCubit` for mixins.
- Add `futureTask` and `streamTask`, which load one part of the state. In a
  Bloc, they are experimental, and load and emit inside its event handlers.
- Add `mutation`, `mutationGroup`, `debounce`, and `throttle`, and
  `disposeWith` for other objects. Everything is disposed when its Cubit or
  Bloc closes.
- Add `context.source`, which looks up a provided Cubit or Bloc for the state
  widgets.
- Add `CubitKit.configure` for the error mapping, and for the observer and
  the default concurrency of mutations.
- Re-export async_state, mutations, rate_kit, and state_widgets.
