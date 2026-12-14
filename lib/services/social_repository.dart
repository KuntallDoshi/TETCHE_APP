import 'dart:math';
import 'dart:typed_data';

import 'package:tetche/models/person.dart';
import 'package:tetche/models/social_data.dart';
import 'package:tetche/services/cache_service.dart';
import 'package:tetche/services/tetche_api.dart';

class SocialRepository {
  SocialRepository(this._api, this._currentAccountId, this._cache);
  final TetcheApi _api;
  final String? Function() _currentAccountId;
  final CacheService _cache;
  final _acceptedPeers = <String, Person>{};
  final _peerByChat = <String, String>{};
  final _peerByRequest = <String, String>{};
  final _loadedPeerAccounts = <String>{};
  final _openingPhotos = <(String, String, String)>{};
  final _openedPhotos = <(String, String, String)>{};

  void clearChatPeers() {
    _acceptedPeers.clear();
    _peerByChat.clear();
    _peerByRequest.clear();
    _loadedPeerAccounts.clear();
    _openedPhotos.clear();
  }

  Future<List<SocialRequest>> requests({
    required bool incoming,
    bool refresh = false,
  }) => _fetchRequests(incoming: incoming, refresh: refresh);

  Future<List<SocialRequest>> _fetchRequests({
    required bool incoming,
    required bool refresh,
    bool acceptedOnly = false,
  }) async {
    final accountId = _currentAccountId();
    final rows = await _pages(
      '/v1/requests',
      'requests',
      accountId: accountId,
      query: {'direction': incoming ? 'incoming' : 'outgoing'},
      cached: !refresh,
    );
    final result = <SocialRequest>[];
    for (final entry in rows) {
      if (_currentAccountId() != accountId) return const [];
      final nested = entry['request'];
      final row = nested is Map<String, dynamic>
          ? {...entry, ...nested}
          : entry;
      final type = _string(row['type'] ?? row['requestType']).toLowerCase();
      if (type != 'chat' && type != 'mate') continue;
      final chatId = _chatReference(row);
      final accepted =
          _isAcceptedRequest(row) || (type == 'chat' && chatId != null);
      if (accepted != acceptedOnly) continue;
      final status = _requestStatus(row);
      if (!accepted &&
          const {
            'declined',
            'rejected',
            'cancelled',
            'canceled',
            'expired',
            'withdrawn',
          }.contains(status))
        continue;
      final id = _referenceId(row['requestId'] ?? row['id'] ?? row['_id']);
      if (id == null) continue;
      Person? peer;
      try {
        peer = await _resolvePerson(row, incoming ? 'fromUser' : 'toUser');
      } on TetcheApiException {
        // A missing profile must not hide a request that can still be handled.
      }
      final request = SocialRequest(
        id,
        peer,
        type == 'mate',
        isAccepted: accepted,
        chatId: chatId,
      );
      if (accepted && accountId == _currentAccountId() && peer != null) {
        _acceptedPeers[peer.id] = peer;
        _peerByRequest[id] = peer.id;
        if (chatId != null) _peerByChat[chatId] = peer.id;
      }
      result.add(request);
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> _pages(
    String path,
    String key, {
    required String? accountId,
    Map<String, String> query = const {},
    required bool cached,
  }) async {
    final rows = <Map<String, dynamic>>[];
    final seen = <String>{};
    String? cursor;
    do {
      if (_currentAccountId() != accountId) return const [];
      final response = await _api.request(
        'GET',
        path,
        query: {...query, 'limit': '50', if (cursor != null) 'cursor': cursor},
        cached: cached,
      );
      rows.addAll(TetcheApi.entries(response, key));
      cursor = _nextCursor(response);
    } while (cursor != null && seen.add(cursor));
    return rows;
  }

  static String? _nextCursor(Object? response) {
    if (response is! Map) return null;
    final data = response['data'];
    for (final scope in [data, response].whereType<Map>()) {
      for (final page in [
        scope,
        scope['pagination'],
        scope['meta'],
        scope['pageInfo'],
      ].whereType<Map>()) {
        if (page['hasNextPage'] == false || page['hasMore'] == false) continue;
        final cursor =
            page['nextCursor'] ??
            page['next_cursor'] ??
            (page['hasNextPage'] == true ? page['endCursor'] : null);
        if (cursor is String && cursor.isNotEmpty && cursor.length <= 200) {
          return cursor;
        }
      }
    }
    return null;
  }

  Future<List<SocialRequest>> acceptedRequests() async {
    final accountId = _currentAccountId();
    if (accountId == null) return const [];
    final serverRequests = await Future.wait([
      _acceptedForDirection(incoming: true),
      _acceptedForDirection(incoming: false),
    ]);
    final requests = <SocialRequest>[];
    for (final group in [
      await _cache.readAcceptedRequests(accountId),
      ...serverRequests,
    ]) {
      for (final request in group) {
        _mergeAccepted(requests, request);
      }
    }
    if (_currentAccountId() != accountId) return const [];
    try {
      for (final chat in await _loadChats(
        refresh: true,
        loadRequestLinks: false,
      )) {
        _mergeAccepted(
          requests,
          SocialRequest(
            chat.id,
            chat.person,
            false,
            isAccepted: true,
            chatId: chat.id,
          ),
        );
      }
    } on TetcheApiException {
      // Keep showing locally saved history if the chats API is unavailable.
    }
    if (_currentAccountId() != accountId) return const [];
    return requests;
  }

  static void _mergeAccepted(List<SocialRequest> items, SocialRequest request) {
    final peer = request.person;
    final index = items.indexWhere(
      (item) =>
          item.id == request.id ||
          (item.isMate == request.isMate &&
              ((request.chatId != null && request.chatId == item.chatId) ||
                  (request.chatId == request.id &&
                      peer != null &&
                      peer.id == item.person?.id))),
    );
    if (index == -1) {
      items.add(request);
      return;
    }
    final previous = items[index];
    items[index] = SocialRequest(
      previous.id,
      peer == null ? previous.person : _mergePeer(peer, previous.person),
      previous.isMate,
      isAccepted: true,
      chatId: request.chatId ?? previous.chatId,
    );
  }

  Future<List<SocialRequest>> _acceptedForDirection({
    required bool incoming,
  }) async {
    try {
      return await _fetchRequests(
        incoming: incoming,
        refresh: true,
        acceptedOnly: true,
      );
    } on TetcheApiException {
      return const [];
    }
  }

  Future<void> respond(
    SocialRequest request, {
    required bool accept,
    required bool incoming,
  }) async {
    final accountId = _currentAccountId();
    final id = request.id;
    final response = await _api.request(
      incoming ? 'POST' : 'DELETE',
      incoming
          ? '/v1/requests/$id/${accept ? 'accept' : 'decline'}'
          : '/v1/requests/$id',
    );
    if (!incoming ||
        !accept ||
        accountId == null ||
        _currentAccountId() != accountId)
      return;

    final peer = request.person;
    final data = response is Map ? response['data'] ?? response : response;
    final chatId =
        (data is Map ? _chatReference(data) : null) ?? request.chatId;
    if (peer != null) {
      _acceptedPeers[peer.id] = peer;
      _peerByRequest[id] = peer.id;
      if (chatId != null) _peerByChat[chatId] = peer.id;
    }
    await _cache.writeAcceptedRequest(
      accountId,
      SocialRequest(
        request.id,
        peer,
        request.isMate,
        isAccepted: true,
        chatId: chatId,
      ),
    );
  }

  Future<void> sendRequest(String id, {required bool mate}) async {
    await _api.request(
      'POST',
      '/v1/requests',
      body: {'type': mate ? 'mate' : 'chat', 'toUserId': id},
    );
  }

  Future<List<Conversation>> chats({bool refresh = false}) =>
      _loadChats(refresh: refresh, loadRequestLinks: true);

  Future<List<Conversation>> _loadChats({
    required bool refresh,
    required bool loadRequestLinks,
  }) async {
    final accountId = _currentAccountId();
    if (accountId == null) return const [];
    if (!_loadedPeerAccounts.contains(accountId)) {
      final peers = await _cache.readAcceptedPeers(accountId);
      final accepted = await _cache.readAcceptedRequests(accountId);
      if (_currentAccountId() != accountId) return const [];
      for (final peer in peers) {
        _acceptedPeers[peer.id] = peer;
      }
      for (final request in accepted) {
        final peer = request.person;
        if (peer == null) continue;
        _acceptedPeers[peer.id] = peer;
        _peerByRequest[request.id] = peer.id;
        final chatId = request.chatId;
        if (chatId != null) _peerByChat[chatId] = peer.id;
      }
      _loadedPeerAccounts.add(accountId);
    }
    final cachedChats = await _cache.readChats(accountId);
    if (_currentAccountId() != accountId) return const [];
    try {
      return await _fetchChats(
        accountId,
        refresh: refresh || cachedChats.isNotEmpty,
        loadRequestLinks: loadRequestLinks,
        cachedPeers: {for (final chat in cachedChats) chat.id: chat.person},
      );
    } on TetcheApiException {
      if (cachedChats.isEmpty) rethrow;
      return cachedChats;
    }
  }

  Future<List<Conversation>> _fetchChats(
    String accountId, {
    required bool refresh,
    required bool loadRequestLinks,
    required Map<String, Person?> cachedPeers,
  }) async {
    final rows = await _pages(
      '/v1/chats',
      'chats',
      accountId: accountId,
      cached: !refresh,
    );
    final requestByChat = <String, String>{};
    final chats = await Future.wait(
      rows.map((row) async {
        final nested = row['chat'];
        final chat = nested is Map<String, dynamic> ? {...row, ...nested} : row;
        final id =
            _chatReference(chat) ?? _referenceId(chat['id'] ?? chat['_id']);
        if (id == null) return null;
        final requestId = _referenceId(
          chat['requestId'] ?? chat['request_id'] ?? chat['request'],
        );
        if (requestId != null) requestByChat[id] = requestId;
        final peer = await _chatPeer(chat, id, accountId, cachedPeers[id]);
        final last = chat['lastMessage'];
        final activity = _chatActivity(chat, peer?.id);
        return Conversation(
          id,
          peer,
          last is Map<String, dynamic> ? _string(last['text']) : _string(last),
          isOnline: activity.isOnline,
          isTyping: activity.isTyping,
          lastSeen: activity.lastSeen,
        );
      }),
    );
    final validChats = chats.whereType<Conversation>().toList();
    if (chats.isNotEmpty && validChats.isEmpty) {
      throw const TetcheApiException(
        'Tetche returned chats without valid IDs.',
      );
    }
    if (_currentAccountId() != accountId) return const [];
    if (loadRequestLinks &&
        validChats.any((chat) => chat.person?.name.trim().isNotEmpty != true)) {
      await Future.wait([
        _acceptedForDirection(incoming: true),
        _acceptedForDirection(incoming: false),
      ]);
      if (_currentAccountId() != accountId) return const [];
      for (var index = 0; index < validChats.length; index++) {
        final chat = validChats[index];
        final peer =
            _acceptedPeers[_peerByChat[chat.id] ??
                _peerByRequest[requestByChat[chat.id]]];
        if (chat.person?.name.trim().isNotEmpty != true && peer != null) {
          validChats[index] = chat.withPerson(peer);
        }
      }
    }
    // Older inbox records sometimes omit peer details. Read a small sample
    // of their actual messages to identify the other participant.
    final unresolved = [
      for (var i = 0; i < validChats.length; i++)
        if (validChats[i].person?.name.trim().isNotEmpty != true) i,
    ];
    for (var offset = 0; offset < unresolved.length; offset += 4) {
      await Future.wait(
        unresolved.skip(offset).take(4).map((index) async {
          if (_currentAccountId() != accountId) return;
          final chat = validChats[index];
          try {
            final response = await _api.request(
              'GET',
              '/v1/chats/${chat.id}/messages',
              query: {'limit': '12'},
              cached: true,
            );
            for (final row in TetcheApi.entries(response, 'messages')) {
              final sender = _messageSender(row);
              final recipient = _referenceId(
                row['recipientId'] ?? row['toUserId'] ?? row['recipient'],
              );
              final id = sender == accountId ? recipient : sender;
              if (id == null || id == accountId) continue;
              if (_currentAccountId() != accountId) return;
              final provider = _personPayload(
                sender == accountId ? row['recipient'] : row['sender'],
              );
              final peer = await _hydratePeer(
                id,
                provider == null
                    ? _acceptedPeers[id]
                    : person(provider, fallbackId: id),
              );
              if (_currentAccountId() != accountId) return;
              _peerByChat[chat.id] = id;
              _acceptedPeers[id] = peer;
              validChats[index] = chat.withPerson(peer);
              break;
            }
          } on TetcheApiException {
            // Keep the conversation available when its history is inaccessible.
          }
        }),
      );
    }
    if (_currentAccountId() != accountId) return const [];
    await _cache.writeChats(accountId, validChats);
    return validChats;
  }

  Future<ChatActivity?> chatActivity(Conversation conversation) async {
    final accountId = _currentAccountId();
    if (accountId == null) return null;
    final response = await _api.request(
      'GET',
      '/v1/chats',
      query: {'limit': '50'},
    );
    if (_currentAccountId() != accountId) return null;
    for (final row in TetcheApi.entries(response, 'chats')) {
      final nested = row['chat'];
      final chat = nested is Map<String, dynamic> ? {...row, ...nested} : row;
      final id =
          _chatReference(chat) ?? _referenceId(chat['id'] ?? chat['_id']);
      if (id == conversation.id)
        return _chatActivity(chat, conversation.person?.id);
    }
    return null;
  }

  static ChatActivity _chatActivity(Map chat, String? peerId) {
    final peer = chat['peer'] ?? chat['otherUser'] ?? chat['otherParticipant'];
    final raw = chat['presence'];
    final peerPresence = peer is Map ? peer['presence'] : null;
    final scoped = raw is Map && peerId != null ? raw[peerId] : null;
    final activity = <dynamic, dynamic>{
      ...chat,
      if (peer is Map) ...peer,
      if (raw is Map) ...raw,
      if (peerPresence is Map) ...peerPresence,
      if (scoped is Map) ...scoped,
    };
    return (
      isOnline: _optionalBool(activity['isOnline'] ?? activity['online']),
      isTyping: _optionalBool(activity['isTyping'] ?? activity['typing']),
      lastSeen: DateTime.tryParse(
        _string(activity['lastSeenAt'] ?? activity['lastSeen']),
      ),
    );
  }

  static String? _chatReference(Map data) => _referenceId(
    data['chatId'] ??
        data['chat_id'] ??
        data['chat'] ??
        data['conversationId'] ??
        data['conversation'],
  );

  static String? _referenceId(Object? value) {
    final id = value is Map
        ? value['userId'] ??
              value['user_id'] ??
              value['id'] ??
              value['_id'] ??
              value['participantId'] ??
              value['participant_id']
        : value;
    return id is String && RegExp(r'^[a-zA-Z0-9_-]{6,128}$').hasMatch(id)
        ? id
        : null;
  }

  Future<Person?> _chatPeer(
    Map<String, dynamic> chat,
    String chatId,
    String accountId,
    Person? cachedPeer,
  ) async {
    final people = <String, Person>{};
    String? peerId;
    void addCandidate(Object? candidate) {
      final data = _personPayload(candidate);
      final user = candidate is Map ? candidate['user'] : null;
      final id =
          _referenceId(user) ?? _referenceId(data) ?? _referenceId(candidate);
      if (id == null || id == accountId) return;
      peerId ??= id;
      if (data != null) {
        people[id] = _mergePeer(person(data, fallbackId: id), people[id]);
      }
    }

    for (final field in const [
      'peer',
      'otherUser',
      'other_user',
      'otherParticipant',
      'peerUser',
      'peerId',
      'otherUserId',
      'other_user_id',
      'peerUserId',
      'participants',
      'participantIds',
      'participantUserIds',
      'participantAId',
      'participantBId',
      'members',
      'memberIds',
      'users',
      'userIds',
      'participant_ids',
      'userA',
      'userB',
      'userAId',
      'userBId',
      'aUserId',
      'bUserId',
      'aId',
      'bId',
      'fromUser',
      'toUser',
      'fromUserId',
      'toUserId',
      'recipient',
      'recipientId',
      'user',
      'person',
      'userId',
    ]) {
      final value = chat[field];
      if (value is List) {
        for (final member in value) {
          addCandidate(member);
        }
      } else {
        addCandidate(value);
      }
    }
    final last = chat['lastMessage'];
    if (last is Map) {
      addCandidate(last['sender']);
      addCandidate(_messageSender(last));
    }
    if (_currentAccountId() != accountId) return null;

    final id =
        peerId ??
        _peerByChat[chatId] ??
        _peerByRequest[_referenceId(
          chat['requestId'] ?? chat['request_id'] ?? chat['request'],
        )] ??
        cachedPeer?.id ??
        _incomingSender(
          await _cache.readMessages(accountId, chatId),
          accountId,
        );
    if (id == null || id == accountId || _currentAccountId() != accountId) {
      return null;
    }
    final known =
        _acceptedPeers[id] ?? (cachedPeer?.id == id ? cachedPeer : null);
    final data = people[id];
    final peer = data == null ? known : _mergePeer(data, known);
    return _hydratePeer(id, peer);
  }

  Future<Person> _hydratePeer(String id, Person? peer) async {
    if (peer != null && peer.name.isNotEmpty && peer.avatarUrl != null) {
      return peer;
    }
    try {
      return _mergePeer((await profile(id)).person, peer);
    } on TetcheApiException {
      return peer ?? person(const {}, fallbackId: id);
    }
  }

  static Person _mergePeer(Person current, Person? fallback) => Person(
    id: current.id,
    name: current.name.isNotEmpty ? current.name : fallback?.name ?? '',
    age: current.age > 0 ? current.age : fallback?.age ?? 0,
    distance: current.distance,
    tone: current.tone,
    x: current.x,
    y: current.y,
    avatarUrl: current.avatarUrl ?? fallback?.avatarUrl,
  );

  static String? _incomingSender(List<ChatMessage> messages, String accountId) {
    for (final message in messages.reversed) {
      final sender = message.senderId;
      if (sender != null && sender != accountId) return sender;
    }
    return null;
  }

  Future<Person?> peerFromMessages(
    Conversation chat,
    List<ChatMessage> messages,
  ) async {
    final accountId = _currentAccountId();
    if (accountId == null) return null;
    final current = chat.person;
    if (current != null &&
        current.name.isNotEmpty &&
        current.avatarUrl != null) {
      return current;
    }
    final id = current?.id ?? _incomingSender(messages, accountId);
    if (id == null || id == accountId) return null;
    final peer = await _hydratePeer(id, current);
    if (_currentAccountId() != accountId) return null;
    _acceptedPeers[id] = peer;
    _peerByChat[chat.id] = id;
    return peer;
  }

  static String? _messageSender(Map row) => _referenceId(
    row['senderId'] ??
        row['sender_id'] ??
        row['fromUserId'] ??
        row['authorId'] ??
        row['userId'] ??
        row['fromId'] ??
        row['sender'] ??
        row['fromUser'] ??
        row['from'],
  );

  Future<List<ChatMessage>> messages(String id) async {
    final accountId = _currentAccountId();
    if (accountId == null) return const [];
    final cached = await _cache.readMessages(accountId, id);
    List<ChatMessage> messages;
    try {
      messages = await _fetchMessages(id);
    } on TetcheApiException {
      if (cached.isEmpty) rethrow;
      messages = cached;
    }
    final opened = await _cache.readOpenedPhotos(accountId, id);
    opened.addAll(
      cached.where((message) => message.photoViewed).map((m) => m.id),
    );
    for (final message in messages) {
      if (message.photoViewed ||
          _openedPhotos.contains((accountId, id, message.id))) {
        opened.add(message.id);
      }
    }
    if (_currentAccountId() != accountId) return const [];
    final result = [
      for (final message in messages)
        if (message.oncePhoto &&
            !message.photoViewed &&
            opened.contains(message.id))
          message.asViewed()
        else
          message,
    ];
    await _cache.writeMessages(accountId, id, result);
    return result;
  }

  Future<List<ChatMessage>> _fetchMessages(String id) async {
    final response = await _api.request(
      'GET',
      '/v1/chats/$id/messages',
      query: {'limit': '50'},
    );
    final rows = TetcheApi.entries(response, 'messages').toList();
    if (rows.every(
      (row) => DateTime.tryParse(_string(row['createdAt'])) != null,
    )) {
      rows.sort(
        (a, b) => _string(a['createdAt']).compareTo(_string(b['createdAt'])),
      );
    }
    final parsed = rows.map((row) {
      final oncePhoto = row['kind'] == 'once_photo';
      return ChatMessage(
        _referenceId(row['messageId']) ?? TetcheApi.id(row),
        _messageSender(row),
        _string(row['text']),
        oncePhoto,
        createdAt: DateTime.tryParse(_string(row['createdAt'])),
        photoUrl: oncePhoto
            ? null
            : TetcheApi.photoUrl(row['url'] ?? row['photoUrl'] ?? row['media']),
        photoViewed:
            oncePhoto &&
            (row['isViewed'] == true ||
                row['viewed'] == true ||
                row['viewedAt'] is String ||
                row['viewed_at'] is String ||
                row['consumedAt'] is String ||
                row['photoViewedAt'] is String ||
                row['openedAt'] is String),
      );
    }).toList();
    return parsed;
  }

  String clientId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> sendText(String id, String text, String clientId) async {
    await _api.request(
      'POST',
      '/v1/chats/$id/messages',
      body: {'kind': 'text', 'clientId': clientId, 'text': text},
    );
  }

  Future<void> markRead(String id, String messageId) async {
    await _api.request(
      'POST',
      '/v1/chats/$id/read',
      body: {'messageId': messageId},
    );
  }

  Future<void> editMessage(String id, String messageId, String text) async {
    await _api.request(
      'PATCH',
      '/v1/chats/$id/messages/$messageId',
      body: {'text': text},
    );
  }

  Future<void> deleteMessage(String id, String messageId) async {
    await _api.request('DELETE', '/v1/chats/$id/messages/$messageId');
  }

  Future<void> endChat(String id) async {
    await _api.request('DELETE', '/v1/chats/$id');
  }

  Future<void> sendPhoto(
    String id,
    Uint8List photo, {
    required bool once,
  }) async {
    final publicId = await _api.uploadImage(
      photo,
      purpose: once ? 'chat_once' : 'chat',
    );
    await _api.request(
      'POST',
      '/v1/chats/$id/messages',
      body: {
        'kind': once ? 'once_photo' : 'photo',
        'clientId': clientId(),
        'publicId': publicId,
      },
    );
  }

  Future<String?> viewOncePhoto(String id, String messageId) async {
    final accountId = _currentAccountId();
    if (accountId == null) {
      throw const TetcheApiException('Sign in to continue.');
    }
    final key = (accountId, id, messageId);
    if (!_openingPhotos.add(key)) {
      throw const TetcheApiException('This photo is already opening.');
    }
    try {
      final opened = await _cache.readOpenedPhotos(accountId, id);
      if (opened.contains(messageId) || _openedPhotos.contains(key))
        return null;
      if (_currentAccountId() != accountId) {
        throw const TetcheApiException('Sign in to continue.');
      }

      Object? response;
      var alreadyOpened = false;
      try {
        response = await _api.request(
          'POST',
          '/v1/chats/$id/messages/$messageId/view',
        );
      } on TetcheApiException catch (error) {
        if (!error.photoAlreadyOpened) rethrow;
        alreadyOpened = true;
      }
      if (_currentAccountId() != accountId) return null;

      // The server consumes the view when the POST succeeds, before the CDN
      // loads the photo. Save that fact independently of message refreshes.
      _openedPhotos.add(key);
      await _cache.markPhotoOpened(accountId, id, messageId);
      if (alreadyOpened) return null;
      final url = _viewUrl(response);
      if (url == null) {
        throw const TetcheApiException(
          'This photo could not be opened.',
          photoAlreadyOpened: true,
        );
      }
      return url;
    } finally {
      _openingPhotos.remove(key);
    }
  }

  static String? _viewUrl(Object? value) {
    if (value is Map) {
      for (final key in const [
        'data',
        'signedUrl',
        'signed_url',
        'signedDeliveryUrl',
        'viewUrl',
        'view_url',
        'photoUrl',
        'mediaUrl',
        'downloadUrl',
        'deliveryUrl',
        'imageUrl',
        'url',
        'photo',
        'media',
        'image',
        'asset',
      ]) {
        final url = _viewUrl(value[key]);
        if (url != null) return url;
      }
    }
    return TetcheApi.photoUrl(value);
  }

  Future<({Person person, String bio})> profile(String id) async {
    final response = TetcheApi.object(
      await _api.request('GET', '/v1/users/$id', cached: true),
    );
    final details = _personPayload(response) ?? response;
    return (
      person: person(details, fallbackId: id),
      bio: _string(details['bio']),
    );
  }

  Future<List<String>> photos(String id, {bool refresh = false}) async {
    final response = await _api.request(
      'GET',
      '/v1/users/$id/posts',
      query: {'limit': '30'},
      cached: !refresh,
    );
    return [
      for (final item in TetcheApi.entries(response, 'posts'))
        if (item['media'] case final List media)
          for (final value in media)
            if (TetcheApi.photoUrl(value) case final String url) url,
    ];
  }

  Future<void> postPhoto(Uint8List photo) async {
    final publicId = await _api.uploadImage(photo, purpose: 'post');
    await _api.request(
      'POST',
      '/v1/posts',
      body: {
        'media': [publicId],
      },
    );
  }

  Future<void> block(String id) async => _api.request('PUT', '/v1/blocks/$id');

  Future<void> unblock(String id) async =>
      _api.request('DELETE', '/v1/blocks/$id');

  Future<List<Person>> blocked() async {
    final response = await _api.request('GET', '/v1/blocks');
    return Future.wait(
      TetcheApi.entries(
        response,
        'blocks',
      ).map((row) => _resolvePerson(row, 'user')),
    );
  }

  Future<void> report(String id, String reason) async {
    await _api.request(
      'POST',
      '/v1/reports',
      body: {'targetType': 'user', 'targetId': id, 'reason': reason},
    );
  }

  Future<Person> _resolvePerson(Map<String, dynamic> row, String field) async {
    final snakeField = field.replaceAllMapped(
      RegExp(r'[A-Z]'),
      (match) => '_${match.group(0)!.toLowerCase()}',
    );
    final alternate = switch (field) {
      'fromUser' => 'sender',
      'toUser' => 'recipient',
      _ => field,
    };
    final nested =
        row[field] ??
        row[snakeField] ??
        row[alternate] ??
        row['user'] ??
        row['person'] ??
        row['profile'];
    final payload = _personPayload(nested);
    final id =
        _referenceId(
          row['${field}Id'] ??
              row['${snakeField}_id'] ??
              row['${alternate}Id'] ??
              row['userId'] ??
              row['user_id'],
        ) ??
        _referenceId(nested) ??
        _referenceId(payload);
    if (id != null) {
      if (field != 'user') {
        return _hydratePeer(
          id,
          payload == null ? null : person(payload, fallbackId: id),
        );
      }
      if (payload != null && _hasPersonData(payload)) {
        return person(payload, fallbackId: id);
      }
      return (await profile(id)).person;
    }
    throw const TetcheApiException(
      'Tetche returned an item without a profile.',
    );
  }

  static Person person(Map<String, dynamic> row, {String? fallbackId}) =>
      Person(
        id: fallbackId ?? TetcheApi.id(row),
        name: _displayName(row),
        age: row['age'] is int ? row['age'] as int : 0,
        distance: '',
        tone: 1,
        x: 0,
        y: 0,
        avatarUrl: _avatarUrl(row),
      );

  static Map<String, dynamic>? _personPayload(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    var payload = value;
    for (final key in const [
      'user',
      'profile',
      'person',
      'publicProfile',
      'public_profile',
    ]) {
      final nested = payload[key];
      if (nested is Map<String, dynamic>) payload = {...payload, ...nested};
    }
    return payload;
  }

  static bool _hasPersonData(Map<String, dynamic> row) =>
      _displayName(row).isNotEmpty || _avatarUrl(row) != null;

  static String _displayName(Map<String, dynamic> row) {
    final name = _string(
      row['name'] ??
          row['displayName'] ??
          row['display_name'] ??
          row['fullName'] ??
          row['full_name'],
    ).trim();
    if (name.isNotEmpty) return name;
    final first = _string(
      row['firstName'] ?? row['first_name'] ?? row['givenName'],
    ).trim();
    final last = _string(
      row['lastName'] ?? row['last_name'] ?? row['familyName'],
    ).trim();
    return [first, last].where((part) => part.isNotEmpty).join(' ');
  }

  static String? _avatarUrl(Map<String, dynamic> row) {
    final userPhoto =
        row['profilePhoto'] ??
        row['profile_photo'] ??
        row['photo'] ??
        row['avatar'] ??
        row['image'];
    final direct =
        row['avatarUrl'] ??
        row['avatar_url'] ??
        row['photoUrl'] ??
        row['photo_url'] ??
        row['profilePhotoUrl'] ??
        row['profile_photo_url'] ??
        row['imageUrl'] ??
        row['image_url'] ??
        userPhoto;
    final url = TetcheApi.photoUrl(direct);
    if (url != null) return url;
    if (userPhoto is Map<String, dynamic>) {
      return TetcheApi.photoUrl(userPhoto['url'] ?? userPhoto['secure_url']);
    }
    return null;
  }

  static bool? _optionalBool(Object? value) => value is bool ? value : null;

  static bool _isAcceptedRequest(Map<String, dynamic> row) {
    if (row['accepted'] == true ||
        row['isAccepted'] == true ||
        row['acceptedAt'] is String ||
        row['accepted_at'] is String) {
      return true;
    }
    return const {
      'accepted',
      'approved',
      'connected',
    }.contains(_requestStatus(row));
  }

  static String _requestStatus(Map<String, dynamic> row) =>
      _string(row['status'] ?? row['state']).trim().toLowerCase();

  static String _string(Object? value) => value is String ? value : '';
}
