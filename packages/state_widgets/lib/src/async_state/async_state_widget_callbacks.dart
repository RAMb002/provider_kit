import 'package:async_state/async_state.dart';
import 'package:flutter/widgets.dart';
import 'package:state_widgets/src/async_state/async_state_details.dart';

// -----------------------------------------------------------------------------
// Builders
// -----------------------------------------------------------------------------

/// Builds the widget for [AsyncInitial].
typedef InitialStateBuilder = Widget Function(BuildContext context);

/// Builds the widget for [AsyncLoading].
///
/// [details] holds the resolved loading message and the progress.
typedef LoadingStateBuilder = Widget Function(
  BuildContext context,
  LoadingStateDetails details,
);

/// Builds the widget for [AsyncData].
///
/// [child] is the widget's `child`, for a subtree that doesn't depend on
/// [data].
typedef DataStateBuilder<T> = Widget Function(
  BuildContext context,
  T data,
  Widget? child,
);

/// Builds the widget for [AsyncError].
///
/// [details] holds the resolved error information, the original error and
/// stack trace, and the retry callback.
typedef ErrorStateBuilder = Widget Function(
  BuildContext context,
  ErrorStateDetails details,
);

/// Builds the widget for empty data: an empty [Iterable] or [Map], or what
/// `emptyWhen` decides.
///
/// [onReload] rebuilds the source when it implements [AsyncOperations], so
/// the loading state shows until the result arrives. It's `null` when the
/// source can't be reloaded.
typedef EmptyStateBuilder = Widget Function(
  BuildContext context,
  VoidCallback? onReload,
);

/// Decides whether [data] counts as empty, in place of the default rule:
/// an empty [Iterable] or [Map].
typedef EmptyWhen<T> = bool Function(T data);

// -----------------------------------------------------------------------------
// Listeners
// -----------------------------------------------------------------------------

/// Called when the state becomes [AsyncInitial].
typedef InitialStateListener = void Function(BuildContext context);

/// Called when the state becomes [AsyncLoading].
///
/// [details] holds the resolved loading message and the progress.
typedef LoadingStateListener = void Function(
  BuildContext context,
  LoadingStateDetails details,
);

/// Called when the state becomes [AsyncData].
typedef DataStateListener<T> = void Function(BuildContext context, T data);

/// Called when the state becomes [AsyncError].
///
/// [details] holds the resolved error information, the original error and
/// stack trace, and the retry callback.
typedef ErrorStateListener = void Function(
  BuildContext context,
  ErrorStateDetails details,
);

/// Called when the state becomes empty data: an empty [Iterable] or [Map],
/// or what `emptyWhen` decides.
///
/// [onReload] rebuilds the source when it implements [AsyncOperations], so
/// the loading state shows until the result arrives. It's `null` when the
/// source can't be reloaded.
typedef EmptyStateListener = void Function(
  BuildContext context,
  VoidCallback? onReload,
);

// -----------------------------------------------------------------------------
// App-wide defaults
// -----------------------------------------------------------------------------

/// Builds the app's default widget for [AsyncInitial].
///
/// [isSliver] is whether the widget is placed where a sliver is expected.
typedef DefaultInitialStateBuilder = Widget Function(
  BuildContext context,
  bool isSliver,
);

/// Builds the app's default widget for [AsyncLoading].
///
/// [isSliver] is whether the widget is placed where a sliver is expected.
typedef DefaultLoadingStateBuilder = Widget Function(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
);

/// Builds the app's default widget for [AsyncError].
///
/// [isSliver] is whether the widget is placed where a sliver is expected.
typedef DefaultErrorStateBuilder = Widget Function(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
);

/// Builds the app's default widget for empty data.
///
/// [onReload] rebuilds the source when it implements [AsyncOperations], so
/// the loading state shows until the result arrives. It's `null` when the
/// source can't be reloaded.
/// [isSliver] is whether the widget is placed where a sliver is expected.
typedef DefaultEmptyStateBuilder = Widget Function(
  BuildContext context,
  VoidCallback? onReload,
  bool isSliver,
);

/// Turns a state message, such as a localization key, into display text.
///
/// Returns `null` when it doesn't handle [message], so that an ancestor's
/// resolver can try.
typedef StateMessageResolver = String? Function(
  BuildContext context,
  String message,
);
