import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:state_widgets/src/async_state/async_state_details.dart';

/// What the async widgets show for a state without any builder, its own or
/// an app-wide one.
///
/// Each widget is centered, uses the app's theme, and fills the remaining
/// space of a scroll view when it's a sliver.

/// Shows nothing.
@internal
Widget builtInInitialWidget(BuildContext context, bool isSliver) {
  return isSliver ? const SliverToBoxAdapter() : const SizedBox.shrink();
}

/// Shows a progress indicator, with the progress when there's one, and the
/// message below it when there's one.
@internal
Widget builtInLoadingWidget(
  BuildContext context,
  LoadingStateDetails details,
  bool isSliver,
) {
  final String? message = details.message;

  return _centered(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(value: details.progress),
        if (message != null && message.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    ),
    isSliver: isSliver,
  );
}

/// Shows the error's message, or "Something went wrong" when it's blank,
/// with a retry button when the error can be retried.
@internal
Widget builtInErrorWidget(
  BuildContext context,
  ErrorStateDetails details,
  bool isSliver,
) {
  final String message = details.message;

  return _centered(
    _StateMessage(
      icon: Icons.error_outline_rounded,
      text: message.trim().isEmpty ? 'Something went wrong' : message,
      actionLabel: 'Retry',
      onAction: details.onRetry,
    ),
    isSliver: isSliver,
  );
}

/// Shows that there's no data, with a refresh button when the source can be
/// refreshed.
@internal
Widget builtInEmptyWidget(
  BuildContext context,
  VoidCallback? onRefresh,
  bool isSliver,
) {
  return _centered(
    _StateMessage(
      icon: Icons.inbox_outlined,
      text: 'No data found',
      actionLabel: 'Refresh',
      onAction: onRefresh,
    ),
    isSliver: isSliver,
  );
}

/// [child] in the center: of the space it's given, or of the remaining space
/// of a scroll view when [isSliver] is `true`.
Widget _centered(Widget child, {required bool isSliver}) {
  final Widget centered = Center(
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );

  if (!isSliver) return centered;

  return SliverFillRemaining(hasScrollBody: false, child: centered);
}

/// An icon, a line of text, and an optional button, one under the other.
class _StateMessage extends StatelessWidget {
  const _StateMessage({
    required this.icon,
    required this.text,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String text;
  final String actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final VoidCallback? onAction = this.onAction;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 48, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(height: 15),
        Text(
          text,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        if (onAction != null) ...[
          const SizedBox(height: 15),
          FilledButton.tonalIcon(
            onPressed: onAction,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(actionLabel),
          ),
        ],
      ],
    );
  }
}
