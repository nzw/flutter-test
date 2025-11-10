import '../../domain/repositories/chat_repository.dart';

class SendChatMessageUseCase {
  final ChatRepository chatRepository;
  SendChatMessageUseCase(this.chatRepository);

  Future<String> execute({
    required String uid,
    required String threadId,
    required String text,
  }) {
    return chatRepository.saveUserMessage(uid: uid, threadId: threadId, text: text);
  }
}


