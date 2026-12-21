import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_details.dart';
import 'package:state_widgets/src/async_state/async_state_widget_callbacks.dart';

/// {@template state_widgets.async_state_widget_defaults}
/// The app's default widgets for async states, and how their messages are
/// resolved.
///
/// Put it above the app. The async widgets use its builders for every state
/// they have no builder of their own for:
///
/// ```dart
/// AsyncStateWidgetDefaults(
///   loadingBuilder: (context, details, isSliver) =>
///       AppLoader(message: details.message, progress: details.progress),
///   errorBuilder: (context, details, isSliver) =>
///       AppError(message: details.message, onRetry: details.onRetry),
///   emptyBuilder: (context, isSliver) => const AppEmpty(),
///   messageResolver: (context, message) => message.tr(),
///   child: const MyApp(),
/// );
/// ```
///
/// Every builder is optional. Without one, initial, loading and error show an
/// empty box, and empty data goes to `dataBuilder`.
///
/// Builders receive `isSliver`, which is `true` when the widget sits where a
/// sliver is expected, such as in a [CustomScrollView].
///
/// ### Messages
///
/// Loading and error messages can be text or localization keys.
/// [messageResolver] turns them into display text before any builder or
/// listener receives them, so localization happens in one place. A resolver
/// returns `null` for a message it doesn't handle, and the nearest ancestor's
/// resolver tries next. A message that no resolver handles is used as it is.
///
/// ### Overriding the defaults in a subtree
///
/// [AsyncStateWidgetDefaults.override] changes some defaults for a screen or
/// a route, and keeps the others:
///
/// ```dart
/// AsyncStateWidgetDefaults.override(
///   context: context,
///   loadingBuilder: (context, details, isSliver) => const ProfileSkeleton(),
///   messageResolver: (context, message) =>
///       message == 'profile.loading' ? 'Loading your profile...' : null,
///   child: const ProfileScreen(),
/// );
/// ```
/// {@endtemplate}
class AsyncStateWidgetDefaults extends InheritedWidget {
  /// {@macro state_widgets.async_state_widget_defaults}
  const AsyncStateWidgetDefaults({
    super.key,
    this.initialBuilder,
    this.loadingBuilder,
    this.errorBuilder,
    this.emptyBuilder,
    this.messageResolver,
    required super.child,
  }) : _parent = null;

  const AsyncStateWidgetDefaults._({
    super.key,
    required this.initialBuilder,
    required this.loadingBuilder,
    required this.errorBuilder,
    required this.emptyBuilder,
    required this.messageResolver,
    required this._parent,
    required super.child,
  });

  /// Overrides the defaults of the nearest [AsyncStateWidgetDefaults] for
  /// [child].
  ///
  /// Each builder given here replaces the inherited one, and each builder
  /// left out keeps it.
  ///
  /// [messageResolver] is tried first. When it returns `null`, the inherited
  /// resolvers try next, nearest first.
  ///
  /// Without an ancestor, it works like the default constructor.
  factory AsyncStateWidgetDefaults.override({
    Key? key,
    required BuildContext context,
    DefaultInitialStateBuilder? initialBuilder,
    DefaultLoadingStateBuilder? loadingBuilder,
    DefaultErrorStateBuilder? errorBuilder,
    DefaultEmptyStateBuilder? emptyBuilder,
    StateMessageResolver? messageResolver,
    required Widget child,
  }) {
    final AsyncStateWidgetDefaults? parent = maybeOf(context);

    return AsyncStateWidgetDefaults._(
      key: key,
      initialBuilder: initialBuilder ?? parent?.initialBuilder,
      loadingBuilder: loadingBuilder ?? parent?.loadingBuilder,
      errorBuilder: errorBuilder ?? parent?.errorBuilder,
      emptyBuilder: emptyBuilder ?? parent?.emptyBuilder,
      messageResolver: messageResolver,
      parent: parent,
      child: child,
    );
  }

  /// Builds the default widget for `AsyncInitial`.
  ///
  /// Without it, the widgets show an empty box.
  final DefaultInitialStateBuilder? initialBuilder;

  /// Builds the default widget for `AsyncLoading`.
  ///
  /// Without it, the widgets show an empty box.
  final DefaultLoadingStateBuilder? loadingBuilder;

  /// Builds the default widget for `AsyncError`.
  ///
  /// Without it, the widgets show an empty box.
  final DefaultErrorStateBuilder? errorBuilder;

  /// Builds the default widget for empty data: an empty `Iterable` or `Map`.
  ///
  /// Without it, empty data goes to `dataBuilder`, unless the widget has an
  /// `emptyBuilder` of its own.
  final DefaultEmptyStateBuilder? emptyBuilder;

  /// Turns loading and error messages into display text.
  ///
  /// Returns `null` for a message it doesn't handle, so that the nearest
  /// ancestor's resolver can try.
  final StateMessageResolver? messageResolver;

  /// The defaults this widget overrides, which resolve the messages that
  /// [messageResolver] doesn't handle.
  final AsyncStateWidgetDefaults? _parent;

  /// Resolves [message] through this widget's resolver, then its ancestors'.
  ///
  /// Returns `null` when no resolver handles it.
  String? _resolve(BuildContext context, String message) {
    return messageResolver?.call(context, message) ??
        _parent?._resolve(context, message);
  }

  /// Whether a resolver differs from [oldWidget]'s, here or in an ancestor.
  bool _resolversDiffer(AsyncStateWidgetDefaults oldWidget) {
    if (messageResolver != oldWidget.messageResolver) return true;

    final AsyncStateWidgetDefaults? parent = _parent;
    final AsyncStateWidgetDefaults? oldParent = oldWidget._parent;

    if (parent == null || oldParent == null) return parent != oldParent;

    return parent._resolversDiffer(oldParent);
  }

  /// The nearest [AsyncStateWidgetDefaults] above [context], or `null`.
  static AsyncStateWidgetDefaults? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AsyncStateWidgetDefaults>();
  }

  /// The nearest [AsyncStateWidgetDefaults] above [context].
  ///
  /// There must be one. Use [maybeOf] when there may be none.
  static AsyncStateWidgetDefaults of(BuildContext context) {
    final AsyncStateWidgetDefaults? defaults = maybeOf(context);

    assert(defaults != null, 'No AsyncStateWidgetDefaults found in context.');

    return defaults!;
  }

  @override
  bool updateShouldNotify(AsyncStateWidgetDefaults oldWidget) {
    return initialBuilder != oldWidget.initialBuilder ||
        loadingBuilder != oldWidget.loadingBuilder ||
        errorBuilder != oldWidget.errorBuilder ||
        emptyBuilder != oldWidget.emptyBuilder ||
        _resolversDiffer(oldWidget);
  }
}

/// Reads the app's [AsyncStateWidgetDefaults] from a [BuildContext].
///
/// Use the getters to show the app's default widget for a state anywhere,
/// such as in a screen of your own:
///
/// ```dart
/// if (isSaving) return context.loadingStateWidget(
///   context,
///   const LoadingStateDetails(message: 'Saving...'),
///   false,
/// );
/// ```
///
/// Each getter returns the builder of the nearest [AsyncStateWidgetDefaults].
/// Without one, it returns a builder of an empty box, or of an empty sliver
/// when `isSliver` is `true`: the same widget the async widgets show.
extension AsyncStateWidgetDefaultsContext on BuildContext {
  /// The app's default builder for `AsyncInitial`.
  DefaultInitialStateBuilder get initialStateWidget {
    return AsyncStateWidgetDefaults.maybeOf(this)?.initialBuilder ??
        _emptyInitialBuilder;
  }

  /// The app's default builder for `AsyncLoading`.
  DefaultLoadingStateBuilder get loadingStateWidget {
    return AsyncStateWidgetDefaults.maybeOf(this)?.loadingBuilder ??
        _emptyLoadingBuilder;
  }

  /// The app's default builder for `AsyncError`.
  DefaultErrorStateBuilder get errorStateWidget {
    return AsyncStateWidgetDefaults.maybeOf(this)?.errorBuilder ??
        _emptyErrorBuilder;
  }

  /// The app's default builder for empty data.
  DefaultEmptyStateBuilder get emptyStateWidget {
    return AsyncStateWidgetDefaults.maybeOf(this)?.emptyBuilder ??
        _emptyEmptyBuilder;
  }

  /// Resolves [message] through the resolvers of the nearest
  /// [AsyncStateWidgetDefaults], nearest first.
  ///
  /// Returns [message] itself when no resolver handles it.
  ///
  /// The async widgets resolve their messages already. Use this for other
  /// messages, such as a mutation's error.
  String resolveMessage(String message) {
    return AsyncStateWidgetDefaults.maybeOf(this)?._resolve(this, message) ??
        message;
  }
}

Widget _emptyInitialBuilder(BuildContext context, bool isSliver) {
  return _emptyStateBox(isSliver: isSliver);
}

Widget _emptyLoadingBuilder(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
) {
  return _emptyStateBox(isSliver: isSliver);
}

Widget _emptyErrorBuilder(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
) {
  return _emptyStateBox(isSliver: isSliver);
}

Widget _emptyEmptyBuilder(BuildContext context, bool isSliver) {
  return _emptyStateBox(isSliver: isSliver);
}

/// What a state shows without any builder: an empty box, or an empty sliver
/// when [isSliver] is `true`.
Widget _emptyStateBox({required bool isSliver}) {
  return isSliver ? const SliverToBoxAdapter() : const SizedBox.shrink();
}
