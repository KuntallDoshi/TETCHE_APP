import 'package:tetche/models/person.dart';

typedef ChatActivity = ({bool? isOnline, bool? isTyping, DateTime? lastSeen});

class SocialRequest {
  const SocialRequest(
    this.id,
    this.person,
    this.isMate, {
    this.isAccepted = false,
    this.chatId,
  });
  final String id;
  final Person? person;
  final bool isMate;
  final bool isAccepted;
  final String? chatId;

  String get title {
    final peer = person;
    return peer == null || peer.name.trim().isEmpty ? 'Chat' : peer.initials;
  }
}

class Conversation {
  const Conversation(
    this.id,
    this.person,
    this.preview, {
    this.isOnline,
    this.isTyping,
    this.lastSeen,
  });
  final String id;
  final Person? person;
  final String preview;
  final bool? isOnline;
  final bool? isTyping;
  final DateTime? lastSeen;

  Conversation withPerson(Person peer) => Conversation(
    id,
    peer,
    preview,
    isOnline: isOnline,
    isTyping: isTyping,
    lastSeen: lastSeen,
  );

  String get title {
    final peer = person;
    return peer == null || peer.name.trim().isEmpty ? 'Chat' : peer.initials;
  }
}

class ChatMessage {
  const ChatMessage(
    this.id,
    this.senderId,
    this.text,
    this.oncePhoto, {
    this.createdAt,
    this.photoUrl,
    this.photoViewed = false,
  });
  final String id;
  final String? senderId;
  final String text;
  final bool oncePhoto;
  final DateTime? createdAt;
  final String? photoUrl;
  final bool photoViewed;

  ChatMessage asViewed() => ChatMessage(
    id,
    senderId,
    text,
    oncePhoto,
    createdAt: createdAt,
    photoViewed: true,
  );
}
