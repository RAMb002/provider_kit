import 'package:change_notifier_kit/src/base/state_listenable.dart';
import 'package:change_notifier_kit/src/view_state/states/view_states.dart';

/// A listenable object that exposes a [ViewState] value.
///
/// Implementations must notify registered listeners whenever the
/// [ViewState] changes.
///
/// This interface specializes [StateListenable] for [ViewState] and provides
/// the foundation for ChangeNotifierKit's ViewState widgets, such as
/// `ViewStateBuilder`, `ViewStateListener`, and `ViewStateConsumer`.
///
/// ViewState notifiers, such as `ViewStateNotifier`, implement this interface.
///
/// You can implement this interface in your own classes to integrate custom
/// ViewState sources seamlessly with ChangeNotifierKit's ViewState widgets.
abstract interface class ViewStateListenable<T>
    implements StateListenable<ViewState<T>> {}