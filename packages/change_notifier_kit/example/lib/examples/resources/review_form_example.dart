import 'package:change_notifier_kit/change_notifier_kit.dart';
import 'package:change_notifier_kit_example/data/catalog.dart';
import 'package:change_notifier_kit_example/data/models.dart';
import 'package:change_notifier_kit_example/data/shop_api.dart';
import 'package:change_notifier_kit_example/widgets/feedback.dart';
import 'package:change_notifier_kit_example/widgets/review_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// A review form: two fields and a mutation, all disposed with it.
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
class ReviewFormExample extends StatefulWidget {
  const ReviewFormExample({super.key, required this.api});

  final ShopApi api;

  @override
  State<ReviewFormExample> createState() => _ReviewFormExampleState();
}

class _ReviewFormExampleState extends State<ReviewFormExample>
    with StateResourcesMixin<ReviewFormExample> {
  late final ReviewFormNotifier form = ReviewFormNotifier(
    widget.api,
    featuredProducts.first,
  ).disposeWith(this);

  @override
  Widget build(BuildContext context) {
    return StateListener(
      source: (context) => form.submitMutation,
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
          ReviewedProductHeader(form.product),
          const SizedBox(height: 24),
          StateBuilder(
            source: (context) => form.rating,
            builder: (context, rating, child) => RatingInput(
              rating: rating,
              onChanged: (rating) => form.rating.state = rating,
            ),
          ),
          const SizedBox(height: 16),
          CommentField(onChanged: (comment) => form.comment.state = comment),
          const SizedBox(height: 24),
          // Follows both the rating and the mutation.
          StateBuilder.combine(
            source: (context) =>
                (rating: form.rating.watch, submit: form.submitMutation.watch),
            builder: (context, state, child) => SubmitButton(
              label: 'Post review',
              isBusy: state.submit.isLoading,
              onPressed: state.rating == 0 ? null : form.submit,
            ),
          ),
        ],
      ),
    );
  }
}
