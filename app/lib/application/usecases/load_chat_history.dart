import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';

class LoadChatHistoryUseCase {
  final ChatRepository chatRepository;
  LoadChatHistoryUseCase(this.chatRepository);

  Stream<List<ChatMessage>> execute(String threadId) {
    return chatRepository.streamMessages(threadId);
  }
}


