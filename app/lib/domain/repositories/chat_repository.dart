import '../entities/chat_message.dart';

abstract class ChatRepository {
  Stream<List<ChatMessage>> streamMessages(String threadId);
  Future<String> saveUserMessage({
    required String uid,
    required String threadId,
    required String text,
  });
  Future<String> saveAssistantMessage({
    required String uid,
    required String threadId,
    required String text,
  });
}


