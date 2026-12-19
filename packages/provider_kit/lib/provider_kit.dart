/// ProviderKit is a Flutter toolkit built on `ChangeNotifier` and
/// `Listenable`. It provides reusable notifiers, reactive widgets, and
/// lifecycle utilities for building simple, predictable, and maintainable
/// applications.
///
/// It works alongside the `provider` package for dependency injection
/// and accessing notifiers from the widget tree.

library;

export 'package:change_notifier_kit/change_notifier_kit.dart'
    hide
        StateListener,
        StateBuilder,
        StateConsumer,
        ViewStateListener,
        ViewStateBuilder,
        ViewStateConsumer;

export 'src/state/index.dart';
export 'src/view_state/index.dart';
