class ChatMessage {
  final String id;
  final String threadId;
  final String uid;
  final String role; // 'user' | 'assistant'
  final String text;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.threadId,
    required this.uid,
    required this.role,
    required this.text,
    required this.createdAt,
  });
}


