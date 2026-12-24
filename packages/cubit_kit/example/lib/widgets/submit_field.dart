import 'package:material_ui/material_ui.dart';

/// A text field that submits its text, and then clears itself.
class SubmitField extends StatefulWidget {
  const SubmitField({
    super.key,
    required this.label,
    required this.icon,
    required this.isBusy,
    required this.onSubmitted,
  });

  final String label;

  /// The icon of the submit button.
  final IconData icon;

  /// Shows a spinner in place of the submit button.
  final bool isBusy;

  final ValueChanged<String> onSubmitted;

  @override
  State<SubmitField> createState() => _SubmitFieldState();
}

class _SubmitFieldState extends State<SubmitField> {
  final TextEditingController _controller = TextEditingController();

  void _submit() {
    final String text = _controller.text.trim();
    if (text.isEmpty || widget.isBusy) return;

    widget.onSubmitted(text);
    _controller.clear();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: TextField(
        controller: _controller,
        onEditingComplete: _submit,
        decoration: InputDecoration(
          hintText: widget.label,
          border: const OutlineInputBorder(),
          suffixIcon: widget.isBusy
              ? const Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : IconButton(
                  tooltip: widget.label,
                  onPressed: _submit,
                  icon: Icon(widget.icon),
                ),
        ),
      ),
    );
  }
}
