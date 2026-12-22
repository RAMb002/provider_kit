import 'package:material_ui/material_ui.dart';

/// The end of a paged list: a spinner, a retry button, or the end.
class LoadMoreFooter extends StatelessWidget {
  const LoadMoreFooter({
    super.key,
    required this.isLoading,
    required this.hasFailed,
    required this.hasMore,
    required this.onRetry,
  });

  final bool isLoading;
  final bool hasFailed;
  final bool hasMore;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (isLoading) {
      child = const SizedBox.square(
        dimension: 24,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (hasFailed) {
      child = TextButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh_rounded),
        label: const Text("Couldn't load more. Retry"),
      );
    } else if (hasMore) {
      child = const SizedBox(height: 24);
    } else {
      child = Text(
        "You've seen everything",
        style: TextStyle(color: Theme.of(context).colorScheme.outline),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(child: child),
    );
  }
}
