import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../../infrastructure/firebase/firebase_service.dart';
import '../../infrastructure/api/chatgpt_api.dart';
import '../../core/logger.dart';

class ChatState {
  final bool loading;
  final String? error;
  final String threadId;
  final List<Map<String, String>> messages; // [{role, text}]

  const ChatState({
    required this.loading,
    required this.threadId,
    required this.messages,
    this.error,
  });

  ChatState copyWith({
    bool? loading,
    String? error,
    String? threadId,
    List<Map<String, String>>? messages,
  }) {
    return ChatState(
      loading: loading ?? this.loading,
      error: error,
      threadId: threadId ?? this.threadId,
      messages: messages ?? this.messages,
    );
  }
}

class ChatViewModel extends StateNotifier<ChatState> {
  final FirebaseService service;
  final ChatGptApi api;

  ChatViewModel(this.service)
      : api = ChatGptApi(service.functions),
        super(const ChatState(loading: false, threadId: '', messages: []));

  Future<void> send(String text) async {
    final uid = service.auth.currentUser?.uid;
    if (uid == null) {
      state = state.copyWith(error: '未ログインです');
      return;
    }
    state = state.copyWith(loading: true, error: null);

    final currentMessages = List<Map<String, String>>.from(state.messages);
    currentMessages.add({'role': 'user', 'text': text});
    state = state.copyWith(messages: currentMessages);

    try {
      final res = await api.sendChat(
        uid: uid,
        text: text,
        threadId: state.threadId.isEmpty ? null : state.threadId,
      );
      final answer = res['answer'] as String? ?? '';
      final threadId = (res['threadId'] as String?) ?? state.threadId;

      final updated = List<Map<String, String>>.from(currentMessages);
      updated.add({'role': 'assistant', 'text': answer});

      state = state.copyWith(
        loading: false,
        threadId: threadId,
        messages: updated,
      );
    } on FirebaseFunctionsException catch (e, st) {
      AppLogger.error('Functions error', e, st);
      state = state.copyWith(loading: false, error: e.message);
    } catch (e, st) {
      AppLogger.error('Unknown error', e, st);
      state = state.copyWith(loading: false, error: 'エラーが発生しました');
    }
  }
}

final firebaseServiceProvider = Provider<FirebaseService>((ref) {
  return FirebaseService();
});

final chatViewModelProvider = StateNotifierProvider<ChatViewModel, ChatState>((ref) {
  final service = ref.watch(firebaseServiceProvider);
  return ChatViewModel(service);
});


