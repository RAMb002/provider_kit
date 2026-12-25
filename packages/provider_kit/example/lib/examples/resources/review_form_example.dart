import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:provider_kit/provider_kit.dart';
import 'package:provider_kit_example/data/catalog.dart';
import 'package:provider_kit_example/data/models.dart';
import 'package:provider_kit_example/data/shop_api.dart';
import 'package:provider_kit_example/widgets/feedback.dart';
import 'package:provider_kit_example/widgets/review_widgets.dart';

/// A review form: two values and a mutation, all disposed with it.
class ReviewFormNotifier extends ResourceNotifier {
  ReviewFormNotifier(this.api, this.product);

  final ShopApi api;
  final Product product;

  late final StateField<int> rating = stateField(0);

  late final StateField<String> comment = stateField('');

  /// Ignores taps while a review is being posted.
  late final Mutation<void> submitMutation = mutation(
    concurrency: MutationConcurrency.ignoreIfBusy,
  );

  Future<void> submit() async {
    await submitMutation.run(
      () => api.submitReview(
        Review(
          productId: product.id,
          rating: rating.state,
          comment: comment.state,
        ),
      ),
    );
  }
}

/// `ResourceNotifier` with `stateField` and `mutation`: each part of the form
/// has its own state, and the mutation tracks posting the review.
class ReviewFormExample extends StatelessWidget {
  const ReviewFormExample({super.key});

  @override
  Widget build(BuildContext context) {
    final Product product = featuredProducts.first;

    return ChangeNotifierProvider(
      create: (context) => ReviewFormNotifier(context.read<ShopApi>(), product),
      child: StateListener(
        source: (context) =>
            context.source<ReviewFormNotifier>().submitMutation,
        listener: (context, submit) => switch (submit) {
          MutationSuccess() => showMessage(context, 'Thanks for your review!'),
          MutationError(:final ErrorInfo errorInfo) => showMessage(
            context,
            errorInfo.message,
          ),
          _ => null,
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ReviewedProductHeader(product),
            const SizedBox(height: 24),
            StateBuilder(
              source: (context) => context.source<ReviewFormNotifier>().rating,
              builder: (context, rating, child) => RatingInput(
                rating: rating,
                onChanged: (rating) =>
                    context.read<ReviewFormNotifier>().rating.state = rating,
              ),
            ),
            const SizedBox(height: 16),
            Builder(
              builder: (context) => CommentField(
                onChanged: (comment) =>
                    context.read<ReviewFormNotifier>().comment.state = comment,
              ),
            ),
            const SizedBox(height: 24),
            // Follows both the rating and the mutation.
            StateBuilder.combine(
              source: (context) {
                final ReviewFormNotifier form = context
                    .source<ReviewFormNotifier>();
                return (
                  rating: form.rating.watch,
                  submit: form.submitMutation.watch,
                );
              },
              builder: (context, state, child) => SubmitButton(
                label: 'Post review',
                isBusy: state.submit.isLoading,
                onPressed: state.rating == 0
                    ? null
                    : () => context.read<ReviewFormNotifier>().submit(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
