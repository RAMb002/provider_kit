import 'package:async_state/async_state.dart';
import 'package:change_notifier_kit/src/state/state_notifier.dart';

/// A notifier that holds an [AsyncState] which you set yourself.
///
/// ```dart
/// class ProfileNotifier extends AsyncStateNotifier<Profile> {
///   ProfileNotifier() : super(const AsyncInitial());
///
///   Future<void> load() async {
///     state = const AsyncLoading();
///     try {
///       state = AsyncData(await repository.fetchProfile());
///     } catch (error, stackTrace) {
///       state = AsyncError(error, stackTrace);
///     }
///   }
/// }
/// ```
///
/// To have the notifier load its own state, extend [FutureNotifier] or
/// [StreamNotifier] instead.
abstract class AsyncStateNotifier<T> extends StateNotifier<AsyncState<T>> {
  /// Creates a notifier that starts with [state].
  AsyncStateNotifier(super.state);

  /// The data of the current [AsyncData] state.
  ///
  /// Throws a [StateError] when the state is not [AsyncData].
  T get data => state.data;

  /// The data of the current [AsyncData] state, or `null` otherwise.
  T? get dataOrNull => state.dataOrNull;
}
