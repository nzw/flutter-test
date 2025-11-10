import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/chat_message.dart';
import '../../domain/repositories/chat_repository.dart';
import 'firebase_service.dart';

class ChatRepositoryImpl implements ChatRepository {
  final FirebaseService service;
  ChatRepositoryImpl(this.service);

  CollectionReference<Map<String, dynamic>> _messagesCol(String uid, String threadId) {
    return service.firestore
        .collection('users').doc(uid)
        .collection('threads').doc(threadId)
        .collection('messages');
  }

  @override
  Stream<List<ChatMessage>> streamMessages(String threadId) {
    final uid = service.auth.currentUser?.uid;
    if (uid == null) {
      return const Stream.empty();
    }
    return _messagesCol(uid, threadId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map((d) {
              final data = d.data();
              return ChatMessage(
                id: d.id,
                threadId: threadId,
                uid: data['uid'] as String? ?? uid,
                role: data['role'] as String? ?? 'user',
                text: data['text'] as String? ?? '',
                createdAt: (data['createdAt'] as Timestamp).toDate(),
              );
            }).toList());
  }

  @override
  Future<String> saveAssistantMessage({
    required String uid,
    required String threadId,
    required String text,
  }) async {
    final ref = _messagesCol(uid, threadId).doc();
    await ref.set({
      'role': 'assistant',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'uid': uid,
    });
    return ref.id;
  }

  @override
  Future<String> saveUserMessage({
    required String uid,
    required String threadId,
    required String text,
  }) async {
    final ref = _messagesCol(uid, threadId).doc();
    await ref.set({
      'role': 'user',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
      'uid': uid,
    });
    return ref.id;
  }
}


