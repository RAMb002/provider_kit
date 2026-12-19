import 'package:change_notifier_kit/src/state/notifiers/state_notifier.dart';
import 'package:change_notifier_kit/src/view_state/base/view_state_listenable.dart';
import 'package:change_notifier_kit/src/view_state/states/view_states.dart';

/// {@template change_notifier_kit.view_state_notifier}
/// A notifier for managing a [ViewState] and exposing it to listeners.
///
/// [ViewStateNotifier] extends [StateNotifier] and implements
/// [ViewStateListenable], providing a convenient base class for notifiers
/// whose state follows the [ViewState] model.
///
/// A view state can represent an initial, loading, data, empty, or error
/// condition.
///
/// ### Example Usage:
/// ```dart
/// class MyViewStateNotifier extends ViewStateNotifier<MyData> {
///   MyViewStateNotifier() : super(InitialState());
///
///   Future<void> fetchData() async {
///     try {
///       state = LoadingState();
///       final data = await fetchDataFromApi();
///       state = DataState(data);
///     } catch (error, stackTrace) {
///       state = ErrorState(error, stackTrace);
///     }
///   }
/// }
/// ```
///
/// {@endtemplate}
abstract class ViewStateNotifier<State> extends StateNotifier<ViewState<State>>
    implements ViewStateListenable<State> {
  /// {@macro change_notifier_kit.view_state_notifier}
  ViewStateNotifier(super.state);

  /// Returns the data from the current [DataState].
  ///
  /// Only use this getter when the current state is known to be a [DataState].
  /// Throws a [StateError] otherwise.
  State get data => state.data;

  /// Returns the data from the current [DataState], or `null` otherwise.
  State? get dataOrNull => state.dataOrNull;
}
