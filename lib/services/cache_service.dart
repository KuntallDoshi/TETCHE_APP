import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/models/social_data.dart';

typedef LiveProfileCache = ({
  String accountId,
  String? avatarUrl,
  AppState state,
});

class CacheService {
  static const _key = 'tetche.app-state.v1';
  static const _liveKey = 'tetche.confirmed-profile.v1';
  static const _chatKeyPrefix = 'tetche.chat-history.v1';
  static const _requestKeyPrefix = 'tetche.request-history.v1';

  static String _openedPhotoPrefix(String accountId, String chatId) =>
      '$_chatKeyPrefix.$accountId.opened.$chatId.';

  Future<Set<String>> readOpenedPhotos(String accountId, String chatId) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final prefix = _openedPhotoPrefix(accountId, chatId);
      return {
        for (final key in preferences.getKeys())
          if (key.startsWith(prefix)) key.substring(prefix.length),
      };
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> markPhotoOpened(
    String accountId,
    String chatId,
    String messageId,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(
        '${_openedPhotoPrefix(accountId, chatId)}$messageId',
        true,
      );
    } catch (_) {}
  }

  Future<List<SocialRequest>> readAcceptedRequests(String accountId) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(
        '$_requestKeyPrefix.$accountId.accepted',
      );
      if (raw == null) return const [];
      final rows = jsonDecode(raw);
      if (rows is! List) return const [];
      return rows.whereType<Map<String, dynamic>>().map((row) {
        final person = row['person'];
        return SocialRequest(
          row['id'] as String,
          person is Map<String, dynamic> ? _personFromCache(person) : null,
          row['isMate'] as bool? ?? false,
          isAccepted: true,
          chatId: row['chatId'] as String?,
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeAcceptedRequest(
    String accountId,
    SocialRequest request,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final history = await readAcceptedRequests(accountId);
      final updated = [
        SocialRequest(
          request.id,
          request.person,
          request.isMate,
          isAccepted: true,
          chatId: request.chatId,
        ),
        ...history.where((item) => item.id != request.id),
      ].take(100);
      await preferences.setString(
        '$_requestKeyPrefix.$accountId.accepted',
        jsonEncode(
          updated
              .map(
                (item) => {
                  'id': item.id,
                  'isMate': item.isMate,
                  'person': item.person == null
                      ? null
                      : _personToCache(item.person!),
                  'chatId': item.chatId,
                },
              )
              .toList(),
        ),
      );
    } catch (_) {}
  }

  Future<List<Conversation>> readChats(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('$_chatKeyPrefix.$uid.chats');
      if (raw == null) return const [];
      final rows = jsonDecode(raw);
      if (rows is! List) return const [];
      return rows.whereType<Map<String, dynamic>>().map((row) {
        final rawPerson = row['person'];
        final person = rawPerson is Map<String, dynamic>
            ? _personFromCache(rawPerson)
            : null;
        return Conversation(
          row['id'] as String,
          person,
          row['preview'] as String? ?? '',
          lastSeen: DateTime.tryParse(row['lastSeen'] as String? ?? ''),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeChats(String uid, List<Conversation> chats) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        '$_chatKeyPrefix.$uid.chats',
        jsonEncode(
          chats
              .take(100)
              .map(
                (chat) => {
                  'id': chat.id,
                  'person': chat.person == null
                      ? null
                      : _personToCache(chat.person!),
                  'preview': chat.preview,
                  'lastSeen': chat.lastSeen?.toIso8601String(),
                },
              )
              .toList(),
        ),
      );
    } catch (_) {}
  }

  Future<List<Person>> readAcceptedPeers(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('$_chatKeyPrefix.$uid.peers');
      if (raw == null) return const [];
      final rows = jsonDecode(raw);
      if (rows is! List) return const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(_personFromCache)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeAcceptedPeer(String uid, Person person) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final peers = await readAcceptedPeers(uid);
      final updated = {
        for (final peer in peers) peer.id: peer,
        person.id: person,
      };
      await preferences.setString(
        '$_chatKeyPrefix.$uid.peers',
        jsonEncode(updated.values.take(100).map(_personToCache).toList()),
      );
    } catch (_) {}
  }

  Future<List<ChatMessage>> readMessages(String uid, String chatId) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString('$_chatKeyPrefix.$uid.$chatId');
      if (raw == null) return const [];
      final rows = jsonDecode(raw);
      if (rows is! List) return const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(
            (row) => ChatMessage(
              row['id'] as String,
              row['senderId'] as String?,
              row['text'] as String? ?? '',
              row['oncePhoto'] as bool? ?? false,
              createdAt: DateTime.tryParse(row['createdAt'] as String? ?? ''),
              photoUrl: row['oncePhoto'] == true
                  ? null
                  : row['photoUrl'] as String?,
              photoViewed: row['photoViewed'] == true,
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> writeMessages(
    String uid,
    String chatId,
    List<ChatMessage> messages,
  ) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(
        '$_chatKeyPrefix.$uid.$chatId',
        jsonEncode(
          messages.reversed
              .take(100)
              .toList()
              .reversed
              .map(
                (message) => {
                  'id': message.id,
                  'senderId': message.senderId,
                  'text': message.text,
                  'oncePhoto': message.oncePhoto,
                  'createdAt': message.createdAt?.toIso8601String(),
                  'photoUrl': message.oncePhoto ? null : message.photoUrl,
                  'photoViewed': message.photoViewed,
                },
              )
              .toList(),
        ),
      );
    } catch (_) {}
  }

  Future<void> clearChatHistory(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      for (final key in preferences.getKeys().where(
        (key) =>
            key.startsWith('$_chatKeyPrefix.$uid.') ||
            key.startsWith('$_requestKeyPrefix.$uid.'),
      )) {
        await preferences.remove(key);
      }
    } catch (_) {}
  }

  Map<String, Object?> _personToCache(Person person) => {
    'id': person.id,
    'name': person.name,
    'age': person.age,
    'tone': person.tone,
    'avatarUrl': person.avatarUrl,
  };

  Person _personFromCache(Map<String, dynamic> row) => Person(
    id: row['id'] as String,
    name: row['name'] as String? ?? '',
    age: row['age'] as int? ?? 0,
    distance: '',
    tone: row['tone'] as int? ?? 1,
    x: 0,
    y: 0,
    avatarUrl: row['avatarUrl'] as String?,
  );

  Future<AppState?> read() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_key);
      return raw == null
          ? null
          : AppState.fromCache(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> write(AppState state) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_key, jsonEncode(state.toCache()));
    } catch (_) {
      // State remains valid in memory when persistent storage is unavailable.
    }
  }

  Future<void> clear() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_key);
  }

  Future<LiveProfileCache?> readLiveProfile(String uid) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final raw = preferences.getString(_liveKey);
      if (raw == null) return null;
      final value = jsonDecode(raw) as Map<String, dynamic>;
      if (value['uid'] != uid || value['accountId'] is! String) return null;
      return (
        accountId: value['accountId'] as String,
        avatarUrl: value['avatarUrl'] as String?,
        state: AppState.fromCache(value['profile'] as Map<String, dynamic>),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> writeLiveProfile(String uid, LiveProfileCache profile) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final state = profile.state;
      await preferences.setString(
        _liveKey,
        jsonEncode({
          'uid': uid,
          'accountId': profile.accountId,
          'avatarUrl': profile.avatarUrl,
          'profile': {
            'firstName': state.firstName,
            'lastName': state.lastName,
            'birthDay': state.birthDay,
            'birthMonth': state.birthMonth,
            'birthYear': state.birthYear,
            'gender': state.gender,
            'bio': state.bio,
            'visible': state.visible,
            'onboardingComplete': state.onboardingComplete,
            'postCount': state.postCount,
            'hasUnreadNotifications': false,
          },
        }),
      );
    } catch (_) {
      // A local cache failure does not undo a successful server update.
    }
  }

  Future<void> clearLiveProfile() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(_liveKey);
    } catch (_) {
      // Firebase sign-out still prevents restoring this account's cache.
    }
  }
}
