import 'package:change_notifier_kit/src/resources/notifier_resources_mixin.dart';
import 'package:flutter/foundation.dart';

/// A [ChangeNotifier] with automatic lifecycle management for ChangeNotifierKit
/// resources.
///
/// Extend this class when you want to use ChangeNotifierKit resources such as
/// [StateField], [Mutation], [MutationGroup], [Debounce], and [Throttle]
/// without manually adding [NotifierResourcesMixin]. For a notifier with a
/// state of its own, extend `StateNotifier`, which provides them too.
///
/// Resources created through [NotifierResourcesMixin] are automatically
/// disposed when this notifier is disposed.
///
/// The notifier itself still follows the normal [ChangeNotifier] lifecycle.
/// Whoever owns the notifier is responsible for disposing it when it is no
/// longer needed.
///
/// Always call `super.dispose()` when overriding [dispose] so that all owned
/// resources are disposed correctly.
///
/// ```dart
/// class SearchNotifier extends ResourceNotifier {
///   late final StateField<String> searchQuery = stateField('');
///   late final Mutation<bool> searchMutation = mutation();
///   late final Debounce searchDebounce = debounce(
///     duration: const Duration(milliseconds: 300),
///   );
/// }
/// ```
///
/// Use [NotifierResourcesMixin] directly when your notifier already extends
/// another base class.
///
/// `ResourceNotifier` is equivalent to:
///
/// ```dart
/// class MyNotifier extends ChangeNotifier
///     with NotifierResourcesMixin {}
/// ```
///
/// `ResourceNotifier` is provided as a convenience for the common case where
/// [ChangeNotifier] is the base class.
abstract class ResourceNotifier extends ChangeNotifier
    with NotifierResourcesMixin {}
