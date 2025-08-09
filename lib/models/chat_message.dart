// Models
import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String type;
  final String? text;
  final String? audioData;
  final String? mediaData;
  final String sender;
  final DateTime? timestamp;
  final bool seen;
  final Map<String, dynamic>? metadata;

  ChatMessage({
    required this.id,
    required this.type,
    this.text,
    this.audioData,
    this.mediaData,
    required this.sender,
    this.timestamp,
    required this.seen,
    this.metadata,
  });


  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChatMessage(
      id: doc.id,
      type: data['type'] ?? 'text',
      text: data['text'],
      audioData: data['audioData'],
      mediaData: data['mediaData'],
      sender: data['sender'] ?? '',
      timestamp: data['timestamp']?.toDate(),
      seen: data['seen'] ?? false,
      metadata: data['metadata'],
    );
  }
  factory ChatMessage.fromMap(Map<String, dynamic> data, String id) {
    return ChatMessage(
      id: id,
      type: data['type'] ?? 'text',
      text: data['text'],
      audioData: data['audioData'],
      mediaData: data['mediaData'],
      sender: data['sender'] ?? '',
      timestamp: data['timestamp']?.toDate(),
      seen: data['seen'] ?? false,
      metadata: data['metadata'],
    );
  }

}
