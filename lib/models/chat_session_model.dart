class ChatSession {
  final int? id;
  final String title;
  final DateTime createdAt;
  final DateTime lastMessageAt;

  ChatSession({
    this.id,
    required this.title,
    required this.createdAt,
    required this.lastMessageAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'lastMessageAt': lastMessageAt.millisecondsSinceEpoch,
    };
  }

  factory ChatSession.fromMap(Map<String, dynamic> map, int id) {
    return ChatSession(
      id: id,
      title: map['title'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt'] as int),
      lastMessageAt: DateTime.fromMillisecondsSinceEpoch(map['lastMessageAt'] as int),
    );
  }
}