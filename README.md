<p align="center">
  <img src="assets/banners/state_kit.png"
   width="100%"
   alt="state_kit"
   style="border-radius: 16px;"
   />
</p>

<p align="center">
  <a href="https://github.com/RAMb002/state_kit/actions/workflows/build.yml"><img src="https://github.com/RAMb002/state_kit/actions/workflows/build.yml/badge.svg" alt="Build"></a>
  <a href="https://app.codecov.io/gh/RAMb002/state_kit"><img src="https://codecov.io/gh/RAMb002/state_kit/branch/main/graph/badge.svg" alt="codecov"></a>
  <a href="https://opensource.org/license/bsd-2-clause/"><img src="https://img.shields.io/badge/License-BSD%202--Clause-blue.svg" alt="License: BSD 2-Clause"></a>
</p>

**state_kit** is a developer toolkit for the state and business logic of Flutter and Dart apps. It speeds up your work, because the code that every screen repeats is already written: loading and refreshing data, handling errors, retrying, submitting forms, and disposing resources. You write only the logic of your app, with minimal boilerplate.

It works with the state management you already use: `ChangeNotifier`, provider, Cubit, or Bloc.

## Choosing a package

Most Flutter apps need only one package: the kit that matches how the app already manages its state. The three kits have largely the same features, so the choice depends on the tools you use, not on what you want to build.

| The app uses | Package |
| --- | --- |
| [provider](https://pub.dev/packages/provider) | [provider_kit](packages/provider_kit/README.md) |
| [Cubit or Bloc](https://pub.dev/packages/flutter_bloc) | [cubit_kit](packages/cubit_kit/README.md) |
| Flutter's `ChangeNotifier`, without provider | [change_notifier_kit](packages/change_notifier_kit/README.md) |

Every kit already includes `async_state`, `mutations`, `state_widgets`, and `rate_kit`, so you do not need to add them separately. If your project uses another state-management package, or none at all, you can use these building blocks on their own.

## Kits

Add one kit to your app and write your business logic in its notifiers, Cubits, or Blocs. The kit takes care of loading, errors, outdated results, and disposal.

| Package | Type | What it does |
| --- | --- | --- |
| [provider_kit](packages/provider_kit/README.md) | Flutter | Notifiers for apps that use provider. Contains everything in `change_notifier_kit`, and finds provided notifiers with `context.source`. |
| [cubit_kit](packages/cubit_kit/README.md) | Flutter | Cubits and Blocs that load their own data and dispose their own resources, built on `flutter_bloc`. |
| [change_notifier_kit](packages/change_notifier_kit/README.md) | Flutter | Notifiers for simple state, futures, and streams that dispose their own resources, built on `ChangeNotifier`. |

## Building blocks

The smaller packages inside the kits. Use one directly when you need only that part. The Dart packages also work without Flutter.

| Package | Type | What it does |
| --- | --- | --- |
| [async_state](packages/async_state/README.md) | Dart | Loads futures and streams into loading, data, and error states, and ignores outdated results. |
| [mutations](packages/mutations/README.md) | Dart | Runs operations that change data, such as signing in or submitting a form, and publishes their progress and result. |
| [state_widgets](packages/state_widgets/README.md) | Flutter | Builds widgets from any state and reacts to its changes, with app-wide loading, error, and empty widgets. |
| [rate_kit](packages/rate_kit/README.md) | Dart | Limits how often an operation runs, with debounce and throttle. |
| [state_core](packages/state_core/README.md) | Dart | Shared base types of these packages. Apps rarely need it directly. |

Each package has its own README, which explains all of its features with examples.

---

<!-- #region contribute -->

### Contribute and connect

- **Bugs and features:** Open an issue in the [issue tracker](https://github.com/RAMb002/state_kit/issues).
- **Contributing:** Pull requests are welcome. Please read the [contributing guide](https://github.com/RAMb002/state_kit/blob/main/CONTRIBUTING.md) first.
- **Connect with me:** [ramprasanth.dev](https://ramprasanth.dev)

<!-- #endregion -->
