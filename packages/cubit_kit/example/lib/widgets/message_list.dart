import 'package:cubit_kit_example/data/models.dart';
import 'package:material_ui/material_ui.dart';

/// The messages of a chat, with the latest at the bottom.
class MessageList extends StatelessWidget {
  const MessageList(this.messages, {super.key});

  final List<ChatMessage> messages;

  @override
  Widget build(BuildContext context) {
    return ListView(
      reverse: true,
      padding: const EdgeInsets.all(16),
      children: [
        for (final ChatMessage message in messages.reversed) _Bubble(message),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;

    return Align(
      alignment: message.isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: message.isMine
              ? colors.primaryContainer
              : colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(message.text),
      ),
    );
  }
}
