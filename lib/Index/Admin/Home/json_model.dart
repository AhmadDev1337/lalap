import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String messageText;
  final String senderId;
  final String receiverId;
  final Timestamp timestamp;
  final String? imageUrl;

  ChatMessage({
    required this.messageText,
    required this.senderId,
    required this.receiverId,
    required this.timestamp,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'messageText': messageText,
      'senderId': senderId,
      'receiverId': receiverId,
      'timestamp': timestamp,
      if (imageUrl != null) 'imageUrl': imageUrl,
    };
  }

  factory ChatMessage.fromMap(Map<String, dynamic> map) {
    return ChatMessage(
      messageText: map['messageText'] ?? '',
      senderId: map['senderId'],
      receiverId: map['receiverId'],
      timestamp: map['timestamp'],
      imageUrl: map['imageUrl'],
    );
  }
}
