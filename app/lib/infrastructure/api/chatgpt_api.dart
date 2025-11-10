import 'package:cloud_functions/cloud_functions.dart';

class ChatGptApi {
  final FirebaseFunctions _functions;
  ChatGptApi(this._functions);

  Future<Map<String, dynamic>> sendChat({
    required String uid,
    required String text,
    String? threadId,
  }) async {
    final callable = _functions.httpsCallable('sendChat');
    final result = await callable.call(<String, dynamic>{
      'uid': uid,
      'text': text,
      if (threadId != null) 'threadId': threadId,
    });
    return Map<String, dynamic>.from(result.data as Map);
  }
}


