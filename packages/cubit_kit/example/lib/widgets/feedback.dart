import 'package:cubit_kit/cubit_kit.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [message] in a snack bar.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Shows why a mutation failed, when it did.
void showFailure(BuildContext context, MutationState<void> state) {
  if (state case MutationError(:final ErrorInfo errorInfo)) {
    showMessage(context, errorInfo.message);
  }
}
