class ChatMessage {
  ChatMessage({
    required this.text,
    required this.time,
    required this.isUser,
  });

  factory ChatMessage.user(String text, String time) {
    return ChatMessage(text: text, time: time, isUser: true);
  }

  factory ChatMessage.agent(String text, String time) {
    return ChatMessage(text: text, time: time, isUser: false);
  }

  final String text;
  final String time;
  final bool isUser;
}
