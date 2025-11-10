class MessageText {
  final String value;

  MessageText(this.value) {
    if (value.isEmpty || value.length > 4000) {
      throw ArgumentError('MessageText must be 1..4000 chars.');
    }
  }
}


