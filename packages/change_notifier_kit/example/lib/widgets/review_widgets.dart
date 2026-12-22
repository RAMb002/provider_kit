import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/widgets/product_thumbnail.dart';
import 'package:material_ui/material_ui.dart';

/// The product being reviewed.
class ReviewedProductHeader extends StatelessWidget {
  const ReviewedProductHeader(this.product, {super.key});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Row(
      spacing: 16,
      children: [
        ProductThumbnail(product.category),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rate your purchase', style: theme.textTheme.bodySmall),
              Text(product.name, style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ],
    );
  }
}

/// Five stars that pick a rating.
class RatingInput extends StatelessWidget {
  const RatingInput({super.key, required this.rating, required this.onChanged});

  final int rating;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final Color color = Theme.of(context).colorScheme.primary;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int star = 1; star <= 5; star++)
          IconButton(
            tooltip: '$star stars',
            iconSize: 36,
            onPressed: () => onChanged(star),
            icon: Icon(
              star <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: color,
            ),
          ),
      ],
    );
  }
}

/// A multi-line field for the review text.
class CommentField extends StatelessWidget {
  const CommentField({super.key, required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      minLines: 4,
      maxLines: 6,
      onChanged: onChanged,
      decoration: const InputDecoration(
        labelText: 'Your review',
        hintText: 'What did you like, or not?',
        alignLabelWithHint: true,
        border: OutlineInputBorder(),
      ),
    );
  }
}

/// A full-width button that shows a spinner while busy.
class SubmitButton extends StatelessWidget {
  const SubmitButton({
    super.key,
    required this.label,
    required this.isBusy,
    required this.onPressed,
  });

  final String label;
  final bool isBusy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: FilledButton(
        onPressed: isBusy ? null : onPressed,
        child: isBusy
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Text(label),
      ),
    );
  }
}
