import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/catalog.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/feedback.dart';
import 'package:cubit_kit_example/widgets/review_widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

typedef ReviewDraft = ({int rating, String comment});

/// A review form: the draft is the state, and a mutation posts it.
class ReviewFormCubit extends SourceCubit<ReviewDraft> {
  ReviewFormCubit(this.api, this.product) : super((rating: 0, comment: ''));

  final ShopApi api;
  final Product product;

  /// Ignores taps while a review is being posted.
  late final Mutation<void> submitMutation = mutation(
    concurrency: MutationConcurrency.ignoreIfBusy,
  );

  void rate(int rating) => emit((rating: rating, comment: state.comment));

  void comment(String comment) {
    emit((rating: state.rating, comment: comment));
  }

  Future<void> submit() async {
    await submitMutation.run(
      () => api.submitReview(
        Review(
          productId: product.id,
          rating: state.rating,
          comment: state.comment,
        ),
      ),
    );
  }
}

/// `mutation`: tracks posting the review, and is disposed with its Cubit.
class ReviewFormExample extends StatelessWidget {
  const ReviewFormExample({super.key});

  @override
  Widget build(BuildContext context) {
    final Product product = featuredProducts.first;

    return BlocProvider(
      create: (context) => ReviewFormCubit(context.read<ShopApi>(), product),
      child: StateListener(
        source: (context) => context.source<ReviewFormCubit>().submitMutation,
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
            StateBuilder.select(
              source: (context) => context.source<ReviewFormCubit>(),
              selector: (draft) => draft.rating,
              builder: (context, rating, child) => RatingInput(
                rating: rating,
                onChanged: (rating) =>
                    context.read<ReviewFormCubit>().rate(rating),
              ),
            ),
            const SizedBox(height: 16),
            Builder(
              builder: (context) => CommentField(
                onChanged: (comment) =>
                    context.read<ReviewFormCubit>().comment(comment),
              ),
            ),
            const SizedBox(height: 24),
            // Follows both the draft and the mutation.
            StateBuilder.combine(
              source: (context) {
                final ReviewFormCubit form = context.source<ReviewFormCubit>();
                return (draft: form.watch, submit: form.submitMutation.watch);
              },
              builder: (context, state, child) => SubmitButton(
                label: 'Post review',
                isBusy: state.submit.isLoading,
                onPressed: state.draft.rating == 0
                    ? null
                    : () => context.read<ReviewFormCubit>().submit(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
