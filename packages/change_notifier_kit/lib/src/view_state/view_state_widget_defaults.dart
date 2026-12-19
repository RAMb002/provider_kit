import 'package:change_notifier_kit/src/view_state/type_defs/view_state_callbacks.dart';
import 'package:flutter/widgets.dart';

/// {@template change_notifier_kit.view_state_widget_defaults}
/// Configures the default UI builders and message resolution for view states.
///
/// Wrap your application's `MaterialApp` with [ViewStateWidgetDefaults] to
/// configure default widgets for initial, loading, error, and empty states.
/// These defaults are used by [ViewStateBuilder] and [ViewStateConsumer]
/// whenever a custom builder is not provided.
///
/// Use [messageResolver] to centralize localization of state messages.
/// Resolvers can use the current [BuildContext] to access your application's
/// localization system. Return `null` when a message cannot be resolved,
/// allowing an ancestor's resolver to try. If no resolver handles the message,
/// the original message is used.
///
/// ### Example
///
/// ```dart
/// ViewStateWidgetDefaults(
///   initialStateBuilder: (_, _) => const SizedBox.shrink(),
///   loadingStateBuilder: (_, details, _) =>
///       Text(details.message ?? 'Loading...'),
///   emptyStateBuilder: (_, details, _) =>
///       Text(details.message ?? 'No results found.'),
///   errorStateBuilder: (_, details, _) =>
///       Text(details.message ?? 'Something went wrong.'),
///   messageResolver: (context, message) {
///     return switch (message) {
///       'profile.loading' => 'Loading profile...',
///       'profile.empty' => 'No profile found.',
///       _ => null,
///     };
///   },
///   child: const MyApp(),
/// );
/// ```
///
/// ### Override defaults for a subtree
///
/// Use [ViewStateWidgetDefaults.override] to customize selected builders or
/// message resolution for a screen or route. Any builders you omit continue
/// to use the inherited defaults. A local message resolver can handle
/// screen-specific messages and return `null` to let ancestor resolvers
/// handle other messages.
///
/// ```dart
/// ViewStateWidgetDefaults.override(
///   context: context,
///   loadingStateBuilder: (_, details, isSliver) =>
///       const Center(child: Text('Loading profile...')),
///   messageResolver: (_, message) {
///     if (message == 'profile.empty') return 'No profile found.';
///     return null;
///   },
///   child: const ProfileScreen(),
/// );
/// ```
///
/// Replace the example strings with values from your localization system.
/// Builders can use `isSliver` to return widgets appropriate for regular
/// or sliver layouts.
///
/// See also:
/// - [ViewStateBuilder], for building UI from a view state.
/// - [ViewStateConsumer], for building UI and listening to state changes.
/// - [ViewStateWidgetDefaults.override], for scoped customization.
/// {@endtemplate}
class ViewStateWidgetDefaults extends InheritedWidget {
  /// {@macro change_notifier_kit.view_state_widget_defaults}
  const ViewStateWidgetDefaults({
    required this.initialStateBuilder,
    required this.loadingStateBuilder,
    required this.errorStateBuilder,
    required this.emptyStateBuilder,
    this.messageResolver,
    required super.child,
    super.key,
  }) : _parentDefaults = null;

  const ViewStateWidgetDefaults._({
    required this.initialStateBuilder,
    required this.loadingStateBuilder,
    required this.errorStateBuilder,
    required this.emptyStateBuilder,
    required this.messageResolver,
    required ViewStateWidgetDefaults parentDefaults,
    required super.child,
    super.key,
  // ignore: prefer_initializing_formals
  }) : _parentDefaults = parentDefaults;

  /// Creates a scoped [ViewStateWidgetDefaults] for a subtree
  /// (e.g., a specific route or screen).
  ///
  /// Any builder explicitly provided to this constructor overrides the
  /// inherited builder for that subtree. Any builder omitted (`null`)
  /// continues to use the inherited builder.
  ///
  /// A [messageResolver] is tried before ancestor resolvers.
  /// If the local resolver returns `null`, resolution continues through
  /// the ancestor defaults until a resolver returns a non-null result.
  ///
  /// If no resolver handles a message, the original message is used.
  factory ViewStateWidgetDefaults.override({
    required BuildContext context,
    required Widget child,
    DefaultInitialStateBuilder? initialStateBuilder,
    DefaultLoadingStateBuilder? loadingStateBuilder,
    DefaultErrorStateBuilder? errorStateBuilder,
    DefaultEmptyStateBuilder? emptyStateBuilder,
    ViewStateMessageResolver? messageResolver,
    Key? key,
  }) {
    final parentDefaults = ViewStateWidgetDefaults.of(context);

    return ViewStateWidgetDefaults._(
      key: key,
      initialStateBuilder:
          initialStateBuilder ?? parentDefaults.initialStateBuilder,
      loadingStateBuilder:
          loadingStateBuilder ?? parentDefaults.loadingStateBuilder,
      errorStateBuilder: errorStateBuilder ?? parentDefaults.errorStateBuilder,
      emptyStateBuilder: emptyStateBuilder ?? parentDefaults.emptyStateBuilder,
      messageResolver: messageResolver,
      parentDefaults: parentDefaults,
      child: child,
    );
  }

  /// Builds the default UI for an initial state.
  ///
  /// Receives the current context and `isSliver`.
  final DefaultInitialStateBuilder initialStateBuilder;

  /// Builds the default UI for a loading state.
  ///
  /// Receives the current context, loading details, and `isSliver`.
  final DefaultLoadingStateBuilder loadingStateBuilder;

  /// Builds the default UI for an error state.
  ///
  /// Receives the current context, error details, and `isSliver`.
  final DefaultErrorStateBuilder errorStateBuilder;

  /// Builds the default UI for an empty state.
  ///
  /// Receives the current context, empty-state details, and `isSliver`.
  final DefaultEmptyStateBuilder emptyStateBuilder;

  /// Resolves a state message using the current build context.
  ///
  /// This resolver is tried before ancestor resolvers.
  /// Return `null` when the message cannot be resolved.
  ///
  /// If no resolver in the inherited defaults hierarchy handles the message,
  /// the original message is used as a fallback.
  final ViewStateMessageResolver? messageResolver;

  /// The ancestor defaults used to continue message resolution.
  final ViewStateWidgetDefaults? _parentDefaults;

  /// Resolves [message] using this widget and its ancestor defaults.
  ///
  /// The nearest resolver that returns a non-null result takes precedence.
  /// Returns `null` when no resolver handles the message.
  String? _resolveMessage(BuildContext context, String message) {
    final resolved = messageResolver?.call(context, message);

    if (resolved != null) {
      return resolved;
    }

    return _parentDefaults?._resolveMessage(context, message);
  }

  /// Whether the message resolver chain has changed.
  ///
  /// Returns `true` if this widget or any of its ancestor defaults
  /// has a different message resolver.
  bool _shouldNotifyForMessageResolverChain(ViewStateWidgetDefaults oldWidget) {
    if (messageResolver != oldWidget.messageResolver) {
      return true;
    }

    final parentDefaults = _parentDefaults;
    final oldParentDefaults = oldWidget._parentDefaults;

    if (parentDefaults == null || oldParentDefaults == null) {
      return parentDefaults != oldParentDefaults;
    }

    return parentDefaults._shouldNotifyForMessageResolverChain(
      oldParentDefaults,
    );
  }

  /// Retrieves the nearest [ViewStateWidgetDefaults] instance
  /// in the widget tree.
  static ViewStateWidgetDefaults? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ViewStateWidgetDefaults>();
  }

  /// Retrieves the nearest [ViewStateWidgetDefaults] instance
  /// in the widget tree.
  ///
  /// Throws an assertion error if no [ViewStateWidgetDefaults] is found.
  static ViewStateWidgetDefaults of(BuildContext context) {
    final ViewStateWidgetDefaults? result = maybeOf(context);
    assert(result != null, 'No ViewStateWidgetDefaults found in context');
    return result!;
  }

  @override
  bool updateShouldNotify(ViewStateWidgetDefaults oldWidget) =>
      oldWidget.initialStateBuilder != initialStateBuilder ||
      oldWidget.loadingStateBuilder != loadingStateBuilder ||
      oldWidget.errorStateBuilder != errorStateBuilder ||
      oldWidget.emptyStateBuilder != emptyStateBuilder ||
      _shouldNotifyForMessageResolverChain(oldWidget);
}

/// Extension on [BuildContext] to easily access the state widget builders
/// and message resolution from [ViewStateWidgetDefaults].
extension ViewStateWidgetsContextX on BuildContext {
  /// Retrieves the initial state widget builder from the nearest
  /// [ViewStateWidgetDefaults].
  DefaultInitialStateBuilder get initialStateWidget =>
      ViewStateWidgetDefaults.of(this).initialStateBuilder;

  /// Retrieves the loading state widget builder from the nearest
  /// [ViewStateWidgetDefaults].
  DefaultLoadingStateBuilder get loadingStateWidget =>
      ViewStateWidgetDefaults.of(this).loadingStateBuilder;

  /// Retrieves the error state widget builder from the nearest
  /// [ViewStateWidgetDefaults].
  DefaultErrorStateBuilder get errorStateWidget =>
      ViewStateWidgetDefaults.of(this).errorStateBuilder;

  /// Retrieves the empty state widget builder from the nearest
  /// [ViewStateWidgetDefaults].
  DefaultEmptyStateBuilder get emptyStateWidget =>
      ViewStateWidgetDefaults.of(this).emptyStateBuilder;

  /// Resolves a view-state message using the nearest [ViewStateWidgetDefaults].
  ///
  /// If no resolver handles the message, the original message is returned.
  /// Returns `null` when [message] is `null`.
  String? resolveViewStateMessage(String? message) {
    if (message == null) return null;

    final defaults = ViewStateWidgetDefaults.maybeOf(this);

    return defaults?._resolveMessage(this, message) ?? message;
  }
}

/// Resolves a state message using the current build context.
///
/// Return `null` when the message cannot be resolved, allowing an
/// ancestor's resolver to try. If no resolver handles the message,
/// the original message is used as a fallback.
typedef ViewStateMessageResolver =
    String? Function(BuildContext context, String message);
