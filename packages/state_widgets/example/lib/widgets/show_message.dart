import 'package:material_ui/material_ui.dart';

/// Shows [message] in a snack bar, in place of the one showing.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
