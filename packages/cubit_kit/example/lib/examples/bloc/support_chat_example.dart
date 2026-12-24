import 'package:cubit_kit/cubit_kit.dart';
import 'package:cubit_kit_example/data/models.dart';
import 'package:cubit_kit_example/data/shop_api.dart';
import 'package:cubit_kit_example/widgets/feedback.dart';
import 'package:cubit_kit_example/widgets/message_list.dart';
import 'package:cubit_kit_example/widgets/submit_field.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

sealed class SupportChatEvent {
  const SupportChatEvent();
}

/// Opens the chat. The retry button adds it too.
final class ChatOpened extends SupportChatEvent {
  const ChatOpened();
}

final class MessageSent extends SupportChatEvent {
  const MessageSent(this.text);

  final String text;
}

/// Follows a chat. The whole state is loaded, so the task needs no `select`
/// and `update`.
class SupportChatBloc
    extends SourceBloc<SupportChatEvent, AsyncState<List<ChatMessage>>> {
  SupportChatBloc(this.api) : super(const AsyncLoading()) {
    on<ChatOpened>((event, emit) => messagesTask.refresh());
    on<MessageSent>((event, emit) => _send(event.text));
  }

  final ShopApi api;

  // ignore: experimental_member_use
  late final StreamTask<List<ChatMessage>> messagesTask = streamTask(
    build: api.watchChat,
    loadEvent: const ChatOpened(),
  );

  late final Mutation<void> sendMutation = mutation();

  Future<void> _send(String text) async {
    await sendMutation.run(() => api.sendMessage(text));
  }
}

/// `SourceBloc` with a `streamTask`: the chat stays open in the handler of
/// `ChatOpened`, while the Bloc handles other events.
class SupportChatExample extends StatelessWidget {
  const SupportChatExample({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) =>
          SupportChatBloc(context.read<ShopApi>())..add(const ChatOpened()),
      child: Column(
        children: [
          Expanded(
            child: AsyncStateBuilder(
              source: (context) => context.source<SupportChatBloc>(),
              dataBuilder: (context, messages, child) => MessageList(messages),
            ),
          ),
          StateConsumer(
            source: (context) => context.source<SupportChatBloc>().sendMutation,
            listener: showFailure,
            builder: (context, send, child) => SafeArea(
              top: false,
              child: SubmitField(
                label: 'Write a message',
                icon: Icons.send_rounded,
                isBusy: send.isLoading,
                onSubmitted: (text) =>
                    context.read<SupportChatBloc>().add(MessageSent(text)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
