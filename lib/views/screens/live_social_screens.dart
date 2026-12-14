import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/models/social_data.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/tetche_api.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

Future<bool> pickAndSharePhoto(BuildContext context) async {
  final repo = AppProvider.read(context).social!;
  final picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1800,
    imageQuality: 88,
  );
  if (picked == null || !context.mounted) return false;
  await repo.postPhoto(await picked.readAsBytes());
  return true;
}

Future<void> _profileSafety(
  BuildContext context,
  String id, {
  required bool block,
  required AppScreen returnTo,
}) async {
  final controller = AppProvider.read(context);
  final choice = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(block ? 'Block this profile?' : 'Report profile'),
      children: [
        for (final (value, label)
            in block
                ? const [('block', 'Block profile')]
                : const [
                    ('harassment', 'Harassment'),
                    ('fake_profile', 'Fake profile'),
                    ('underage', 'Underage'),
                    ('spam', 'Spam'),
                    ('other', 'Other'),
                  ])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, value),
            child: Text(label),
          ),
      ],
    ),
  );
  if (choice == null || !context.mounted) return;
  try {
    if (block) {
      await controller.social!.block(id);
      if (context.mounted) controller.go(returnTo);
    } else {
      await controller.social!.report(id, choice);
      if (context.mounted) showPrototypeMessage(context, 'Report sent');
    }
  } on TetcheApiException catch (error) {
    if (context.mounted) showPrototypeMessage(context, error.message);
  }
}

class LiveRequestsScreen extends StatefulWidget {
  const LiveRequestsScreen({super.key});

  @override
  State<LiveRequestsScreen> createState() => _LiveRequestsScreenState();
}

class _LiveRequestsScreenState extends State<LiveRequestsScreen> {
  Future<List<SocialRequest>>? _requests;
  int _tab = 0;
  bool _active = false;
  int _revision = -1;
  final _pending = <String>{};
  final _resolved = <String>{};
  final _outcomes = <String, bool>{};
  String _search = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.watch(context);
    final active = controller.state.screen == AppScreen.requests;
    if (active && (!_active || _revision != controller.notificationsRevision)) {
      _revision = controller.notificationsRevision;
      _requests = _loadRequests();
    }
    _active = active;
  }

  Future<List<SocialRequest>> _loadRequests({bool refresh = false}) {
    final social = AppProvider.read(context).social!;
    if (_tab == 2) return social.acceptedRequests();
    return social.requests(incoming: _tab == 0, refresh: refresh);
  }

  Future<void> _refresh() async {
    final future = _loadRequests(refresh: true);
    setState(() {
      _requests = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _respond(SocialRequest request, bool accept) async {
    if (_tab == 2) return;
    final incoming = _tab == 0;
    if (!_pending.add(request.id)) return;
    setState(() {});
    try {
      await AppProvider.read(
        context,
      ).respondToRequest(request, accept: accept, incoming: incoming);
      if (mounted) {
        _outcomes[request.id] = accept;
        setState(() => _resolved.add(request.id));
        if (!MediaQuery.disableAnimationsOf(context)) {
          await Future<void>.delayed(const Duration(milliseconds: 180));
        }
        if (mounted) await _refresh();
      }
    } on TetcheApiException catch (error) {
      if (mounted) showPrototypeMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _pending.remove(request.id));
    }
  }

  @override
  Widget build(BuildContext context) => TetcheBody(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PageTitle('requests', compact: true),
        TextField(
          onChanged: (value) =>
              setState(() => _search = value.trim().toLowerCase()),
          decoration: const InputDecoration(
            hintText: 'Search requests',
            prefixIcon: Icon(Icons.search_rounded),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.canvas,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            children: [
              for (final tab in [0, 1, 2])
                Expanded(
                  child: Semantics(
                    selected: _tab == tab,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: _tab == tab
                            ? AppColors.white
                            : Colors.transparent,
                        foregroundColor: _tab == tab
                            ? AppColors.ink
                            : AppColors.muted,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        if (_tab == tab) return;
                        setState(() => _tab = tab);
                        _refresh();
                      },
                      child: FutureBuilder<List<SocialRequest>>(
                        future: _requests,
                        builder: (_, snap) {
                          final label = switch (tab) {
                            0 => 'Received',
                            1 => 'Sent',
                            _ => 'Accepted',
                          };
                          if (_tab != tab ||
                              snap.connectionState != ConnectionState.done ||
                              !snap.hasData)
                            return FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label),
                            );
                          final count = tab == 2
                              ? snap.data!.length
                              : snap.data!
                                    .where(
                                      (request) =>
                                          !_resolved.contains(request.id),
                                    )
                                    .length;
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$label · $count'),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: _LiveList<SocialRequest>(
            key: ValueKey(_tab),
            future: _requests,
            onRefresh: _refresh,
            empty: switch (_tab) {
              0 => 'No requests received yet',
              1 => 'No requests sent yet',
              _ => 'Accepted requests will appear here',
            },
            include: (request) =>
                (_tab == 2
                    ? request.isAccepted
                    : !_resolved.contains(request.id)) &&
                (_search.isEmpty ||
                    (request.person?.name ?? request.title)
                        .toLowerCase()
                        .contains(_search)),
            row: (request) => AnimatedSize(
              key: ValueKey(request.id),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 170),
              alignment: Alignment.topCenter,
              child: AnimatedSlide(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                offset: _resolved.contains(request.id)
                    ? Offset(_outcomes[request.id] == true ? .18 : -.18, 0)
                    : Offset.zero,
                child: AnimatedOpacity(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  opacity: _resolved.contains(request.id) ? 0 : 1,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.line),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            ProfilePortrait(
                              url: request.person?.avatarUrl,
                              size: 54,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    [
                                      request.title,
                                      if ((request.person?.age ?? 0) > 0)
                                        request.person!.age,
                                    ].join('  '),
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    request.isMate
                                        ? 'Mate request'
                                        : 'Chat request',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_tab == 2)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: AppColors.softCobalt,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  child: Text(
                                    'Accepted',
                                    style: TextStyle(
                                      color: AppColors.cobalt,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            if (_tab == 1)
                              TextButton(
                                onPressed: _pending.contains(request.id)
                                    ? null
                                    : () => _respond(request, false),
                                child: const Text('Withdraw'),
                              ),
                          ],
                        ),
                        if (_tab == 0) ...[
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: OutlinedButton(
                                  onPressed: _pending.contains(request.id)
                                      ? null
                                      : () => _respond(request, false),
                                  child: const Text('Not now'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: FilledButton(
                                  onPressed: _pending.contains(request.id)
                                      ? null
                                      : () => _respond(request, true),
                                  child: const Text('Accept'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class LiveChatsScreen extends StatefulWidget {
  const LiveChatsScreen({super.key});
  @override
  State<LiveChatsScreen> createState() => _LiveChatsScreenState();
}

class _LiveChatsScreenState extends State<LiveChatsScreen> {
  Future<List<Conversation>>? _chats;
  bool _active = false;
  int _revision = -1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.watch(context);
    final active = controller.state.screen == AppScreen.chats;
    if (active && (!_active || _revision != controller.notificationsRevision)) {
      _revision = controller.notificationsRevision;
      _chats = controller.social!.chats();
    }
    _active = active;
  }

  Future<void> _refresh() async {
    final future = AppProvider.read(context).social!.chats(refresh: true);
    setState(() {
      _chats = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  String _query = '';
  bool _sharing = false;

  Future<void> _sharePhoto() async {
    setState(() => _sharing = true);
    try {
      final shared = await pickAndSharePhoto(context);
      if (mounted && shared) showPrototypeMessage(context, 'Photo shared');
    } on Exception catch (error) {
      if (mounted)
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not share the photo.',
        );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.read(context);
    return TetcheBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: PageTitle('chats', compact: true)),
              IconButton.filled(
                tooltip: 'Share a photo',
                onPressed: _sharing ? null : _sharePhoto,
                icon: const Icon(Icons.photo_camera_outlined),
              ),
            ],
          ),
          TextField(
            textInputAction: TextInputAction.search,
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: 'Search your connects',
              prefixIcon: const Icon(Icons.search_rounded),
              isDense: true,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: AppColors.cobalt),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _LiveList<Conversation>(
              future: _chats,
              onRefresh: _refresh,
              empty: _query.isEmpty
                  ? 'Accepted chat requests will appear here'
                  : 'No matching conversations',
              include: (chat) =>
                  chat.title.toLowerCase().contains(_query) ||
                  chat.preview.toLowerCase().contains(_query),
              header: (chats) {
                final connects = chats
                    .where((chat) => chat.preview.isEmpty)
                    .toList();
                if (_query.isNotEmpty || connects.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FieldLabel('NEW CONNECTS'),
                    SizedBox(
                      height: 90,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: connects.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (_, i) {
                          final chat = connects[i];
                          return InkWell(
                            onTap: () => controller.openConversation(chat),
                            child: Column(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: AppColors.cobalt),
                                  ),
                                  child: PersonAvatar(
                                    person: chat.person,
                                    size: 54,
                                    showLabel: false,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  chat.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
              row: (chat) => ListTile(
                tileColor: chat.preview.isEmpty ? AppColors.softCobalt : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 4,
                  horizontal: 10,
                ),
                leading: ProfilePortrait(url: chat.person?.avatarUrl, size: 50),
                title: Text(
                  chat.title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                subtitle: Text(
                  chat.isTyping == true
                      ? 'typing…'
                      : chat.preview.isEmpty
                      ? 'Say hi'
                      : chat.preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => controller.openConversation(chat),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LiveChatScreen extends StatefulWidget {
  const LiveChatScreen({super.key});
  @override
  State<LiveChatScreen> createState() => _LiveChatScreenState();
}

class _TypingCaption extends StatefulWidget {
  const _TypingCaption();

  @override
  State<_TypingCaption> createState() => _TypingCaptionState();
}

class _TypingCaptionState extends State<_TypingCaption>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    lowerBound: 0.55,
    value: 1,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
      _pulse.value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _pulse,
    child: const Text(
      'typing…',
      style: TextStyle(color: AppColors.cobalt, fontSize: 12),
    ),
  );
}

class _LiveChatScreenState extends State<LiveChatScreen>
    with WidgetsBindingObserver {
  final _input = TextEditingController();
  Future<List<ChatMessage>>? _messages;
  int _revision = -1;
  String? _readId;
  String? _retryText;
  String? _clientId;
  final _openedPhotos = <String>{};
  bool _sending = false;
  Timer? _activityTimer;
  ChatActivity? _activity;
  String? _activityChatId;
  bool _activityPending = false;
  DateTime? _activityBackoff;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _activityTimer?.cancel();
    _input.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.watch(context);
    final chatId = controller.state.screen == AppScreen.chat
        ? controller.activeChat?.id
        : null;
    if (_activityChatId != chatId) {
      _activityChatId = chatId;
      _activity = null;
      _activityBackoff = null;
      _syncActivityTimer();
    }
    if (_revision != controller.notificationsRevision) {
      _revision = controller.notificationsRevision;
      _messages = _load();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _syncActivityTimer();

  void _syncActivityTimer() {
    _activityTimer?.cancel();
    _activityTimer = null;
    if (_activityChatId == null ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    unawaited(_refreshActivity());
    _activityTimer = Timer.periodic(
      const Duration(seconds: 6),
      (_) => unawaited(_refreshActivity()),
    );
  }

  Future<void> _refreshActivity() async {
    if (!mounted ||
        _activityPending ||
        _activityBackoff?.isAfter(DateTime.now()) == true)
      return;
    final controller = AppProvider.read(context);
    final chat = controller.activeChat;
    if (chat == null ||
        chat.id != _activityChatId ||
        controller.state.screen != AppScreen.chat ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _activityPending = true;
    try {
      final activity = await controller.social!.chatActivity(chat);
      final updated =
          activity ??
          (isOnline: null, isTyping: null, lastSeen: _activity?.lastSeen);
      if (mounted && chat.id == _activityChatId && updated != _activity) {
        setState(() => _activity = updated);
      }
    } on TetcheApiException {
      if (mounted && chat.id == _activityChatId) {
        _activityBackoff = DateTime.now().add(const Duration(seconds: 30));
        setState(
          () => _activity = (
            isOnline: null,
            isTyping: null,
            lastSeen: _activity?.lastSeen,
          ),
        );
      }
    } finally {
      _activityPending = false;
    }
  }

  Future<List<ChatMessage>> _load() async {
    final controller = AppProvider.read(context);
    final chat = controller.activeChat;
    if (chat == null) return const [];
    final repo = controller.social!;
    final messages = await repo.messages(chat.id);
    if (mounted) {
      final peer = await repo.peerFromMessages(chat, messages);
      if (mounted && peer != null) {
        controller.updateConversationPeer(chat, peer);
      }
    }
    final last = messages.lastOrNull;
    if (mounted &&
        last != null &&
        last.id != _readId &&
        last.senderId != null &&
        last.senderId != controller.accountId) {
      try {
        await repo.markRead(chat.id, last.id);
        _readId = last.id;
      } on TetcheApiException {
        // Delivery of the read receipt can be retried on the next refresh.
      }
    }
    return messages;
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() {
      _messages = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  Future<void> _send() async {
    final controller = AppProvider.read(context);
    final chat = controller.activeChat;
    final text = _input.text.trim();
    if (chat == null || _sending || text.isEmpty) return;
    setState(() => _sending = true);
    final repo = controller.social!;
    try {
      if (_retryText != text || _clientId == null) {
        _retryText = text;
        _clientId = repo.clientId();
      }
      await repo.sendText(chat.id, text, _clientId!);
      _clientId = null;
      _retryText = null;
      if (mounted && _input.text.trim() == text) _input.clear();
      if (mounted) await _refresh();
    } on Exception catch (error) {
      if (mounted) {
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not send this message.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _sendPhoto() async {
    final chat = AppProvider.read(context).activeChat;
    if (chat == null || _sending) return;
    final once = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(title: Text('Send a photo')),
            ListTile(
              leading: const Icon(Icons.visibility_off_outlined),
              title: const Text('View once'),
              subtitle: const Text('The photo can only be opened once.'),
              onTap: () => Navigator.pop(sheet, true),
            ),
            ListTile(
              leading: const Icon(Icons.photo_outlined),
              title: const Text('Keep in chat'),
              subtitle: const Text('The photo stays with your messages.'),
              onTap: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    );
    if (once == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1800,
        imageQuality: 88,
      );
      if (picked == null || !mounted) return;
      await AppProvider.read(
        context,
      ).social!.sendPhoto(chat.id, await picked.readAsBytes(), once: once);
      if (mounted) await _refresh();
    } on Exception catch (error) {
      if (mounted)
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not send this photo.',
        );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _openPhoto(Conversation chat, String id) async {
    if (!_openedPhotos.add(id)) return;
    setState(() {});
    final repo = AppProvider.read(context).social!;
    try {
      final url = await repo.viewOncePhoto(chat.id, id);
      if (!mounted || url == null) return;
      final image = NetworkImage(url);
      try {
        await showDialog<void>(
          context: context,
          builder: (_) => Dialog(
            child: Image(
              image: image,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Padding(
                padding: EdgeInsets.all(20),
                child: Text('This photo could not be opened.'),
              ),
            ),
          ),
        );
      } finally {
        await image.evict();
      }
    } on TetcheApiException catch (error) {
      if (mounted) {
        if (!error.photoAlreadyOpened) {
          setState(() => _openedPhotos.remove(id));
        }
        showPrototypeMessage(context, error.message);
      }
    }
  }

  Future<void> _editMessage(Conversation chat, ChatMessage message) async {
    final repo = AppProvider.read(context).social!;
    var text = message.text;
    final edit = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Edit message'),
        content: TextFormField(
          initialValue: text,
          autofocus: true,
          maxLength: 4000,
          onChanged: (value) => text = value,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || edit == null || edit.isEmpty || edit == message.text) {
      return;
    }
    try {
      await repo.editMessage(chat.id, message.id, edit);
      if (mounted) await _refresh();
    } on TetcheApiException catch (error) {
      if (mounted) showPrototypeMessage(context, error.message);
    }
  }

  Future<void> _delete(Conversation chat, {ChatMessage? message}) async {
    final controller = AppProvider.read(context);
    final chatOnly = message == null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(chatOnly ? 'End this chat?' : 'Delete this message?'),
        content: const Text('This removes it for both people.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(chatOnly ? 'End chat' : 'Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      if (message == null) {
        await controller.social!.endChat(chat.id);
        if (mounted) controller.go(AppScreen.chats);
      } else {
        await controller.social!.deleteMessage(chat.id, message.id);
        if (mounted) await _refresh();
      }
    } on TetcheApiException catch (error) {
      if (mounted) showPrototypeMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final chat = controller.activeChat;
    final activity =
        _activity ??
        (
          isTyping: chat?.isTyping,
          isOnline: chat?.isOnline,
          lastSeen: chat?.lastSeen,
        );
    return TetchePage(
      padding: EdgeInsets.zero,
      background: const Color(0xFFF6F6FA),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Material(
              color: AppColors.white,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    BackButton(onPressed: () => controller.go(AppScreen.chats)),
                    ProfilePortrait(url: chat?.person?.avatarUrl, size: 40),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            chat?.person?.name.isNotEmpty == true
                                ? chat!.person!.name
                                : (chat?.title ?? 'Chat'),
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (activity.isTyping == true)
                            const _TypingCaption()
                          else if (activity.isOnline == true)
                            const Text(
                              'online',
                              style: TextStyle(
                                color: AppColors.cobalt,
                                fontSize: 12,
                              ),
                            )
                          else if (activity.isOnline == false)
                            Text(
                              activity.lastSeen == null
                                  ? 'offline'
                                  : 'last seen ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(activity.lastSeen!.toLocal()))}',
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (chat != null)
                      PopupMenuButton<String>(
                        tooltip: 'Chat safety',
                        icon: const Icon(Icons.shield_outlined),
                        onSelected: (action) {
                          if (action == 'end') {
                            _delete(chat);
                            return;
                          }
                          final id = chat.person?.id;
                          if (id != null)
                            _profileSafety(
                              context,
                              id,
                              block: action == 'block',
                              returnTo: AppScreen.chats,
                            );
                        },
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'block',
                            enabled: chat.person != null,
                            child: const Text('Block person'),
                          ),
                          PopupMenuItem(
                            value: 'report',
                            enabled: chat.person != null,
                            child: const Text('Report person'),
                          ),
                          const PopupMenuItem(
                            value: 'end',
                            child: Text('End chat'),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            if (chat != null) ...[
              Expanded(
                child: _LiveList<ChatMessage>(
                  future: _messages,
                  onRefresh: _refresh,
                  empty: 'Say hi',
                  row: (message) {
                    final mine = message.senderId == controller.accountId;
                    final seen =
                        message.photoViewed ||
                        _openedPhotos.contains(message.id);
                    return Align(
                      alignment: mine
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 270),
                        margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: mine ? AppColors.cobalt : AppColors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(20),
                            topRight: const Radius.circular(20),
                            bottomLeft: Radius.circular(mine ? 20 : 5),
                            bottomRight: Radius.circular(mine ? 5 : 20),
                          ),
                        ),
                        child: message.oncePhoto
                            ? TextButton.icon(
                                onPressed: mine || seen
                                    ? null
                                    : () => _openPhoto(chat, message.id),
                                style: TextButton.styleFrom(
                                  disabledForegroundColor: mine
                                      ? AppColors.white
                                      : AppColors.muted,
                                ),
                                icon: const Icon(Icons.hide_image_outlined),
                                label: Text(
                                  seen
                                      ? 'Photo opened'
                                      : mine
                                      ? 'One-time photo sent'
                                      : 'Open photo once',
                                ),
                              )
                            : message.photoUrl != null
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: Image.network(
                                  message.photoUrl!,
                                  width: 220,
                                  height: 220,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const SizedBox(
                                    width: 220,
                                    height: 100,
                                    child: Center(
                                      child: Text('Photo unavailable'),
                                    ),
                                  ),
                                ),
                              )
                            : mine
                            ? GestureDetector(
                                onLongPress: () async {
                                  final action =
                                      await showModalBottomSheet<String>(
                                        context: context,
                                        builder: (sheet) => SafeArea(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              ListTile(
                                                title: const Text(
                                                  'Edit message',
                                                ),
                                                onTap: () => Navigator.pop(
                                                  sheet,
                                                  'edit',
                                                ),
                                              ),
                                              ListTile(
                                                title: const Text(
                                                  'Delete message',
                                                ),
                                                onTap: () => Navigator.pop(
                                                  sheet,
                                                  'delete',
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                  if (!mounted) return;
                                  if (action == 'edit') {
                                    await _editMessage(chat, message);
                                  }
                                  if (action == 'delete') {
                                    await _delete(chat, message: message);
                                  }
                                },
                                child: Text(
                                  message.text,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                  ),
                                ),
                              )
                            : Text(message.text),
                      ),
                    );
                  },
                ),
              ),
              if (MediaQuery.viewInsetsOf(context).bottom == 0)
                SizedBox(
                  height: 44,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final phrase in [
                        'Coffee this week?',
                        'Haha',
                        'Where are you now?',
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ActionChip(
                            label: Text(phrase),
                            onPressed: () {
                              final text = _input.text.isEmpty
                                  ? phrase
                                  : '${_input.text} $phrase';
                              if (text.characters.length <= 4000) {
                                _input.value = TextEditingValue(
                                  text: text,
                                  selection: TextSelection.collapsed(
                                    offset: text.length,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              Material(
                color: AppColors.white,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Send one-time photo',
                        onPressed: _sending ? null : _sendPhoto,
                        icon: const Icon(Icons.photo_camera_outlined),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: TextField(
                          controller: _input,
                          maxLength: 4000,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _send(),
                          decoration: InputDecoration(
                            hintText: chat.person == null
                                ? 'Message'
                                : 'Message ${chat.title}',
                            counterText: '',
                            isDense: true,
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Send',
                        onPressed: _sending ? null : _send,
                        color: AppColors.cobalt,
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ] else
              const Text('Conversation unavailable'),
          ],
        ),
      ),
    );
  }
}

class LivePersonScreen extends StatefulWidget {
  const LivePersonScreen({super.key});
  @override
  State<LivePersonScreen> createState() => _LivePersonScreenState();
}

class _LivePersonScreenState extends State<LivePersonScreen> {
  Future<({Person person, String bio})>? _profile;
  Future<List<String>>? _photos;
  final _sent = <bool>{};
  bool _busy = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.read(context);
    final id = controller.state.profileId;
    _profile ??= controller.social!.profile(id);
  }

  Future<void> _request(String id, {required bool mate}) async {
    if (_busy || _sent.contains(mate)) return;
    setState(() => _busy = true);
    try {
      await AppProvider.read(context).social!.sendRequest(id, mate: mate);
      if (mounted) {
        setState(() => _sent.add(mate));
        showPrototypeMessage(context, 'Request sent');
      }
    } on TetcheApiException catch (error) {
      if (mounted) showPrototypeMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TetchePage(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const FormTopBar(backTo: AppScreen.explore),
        Expanded(
          child: FutureBuilder(
            future: _profile,
            builder: (context, snapshot) {
              if (snapshot.hasError) return _LoadError(snapshot.error);
              final profile = snapshot.data;
              if (profile == null) {
                return const Center(child: CircularProgressIndicator());
              }
              final person = profile.person;
              return ListView(
                padding: EdgeInsets.zero,
                children: [
                  Row(
                    children: [
                      ProfilePortrait(url: person.avatarUrl, size: 96),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              person.initials,
                              style: const TextStyle(
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (person.age > 0)
                              Text(
                                '${person.age} years old',
                                style: const TextStyle(color: AppColors.muted),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (profile.bio.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Text(
                        profile.bio,
                        style: const TextStyle(fontSize: 16, height: 1.4),
                      ),
                    ),
                  const SizedBox(height: 22),
                  PrimaryButton(
                    label: _sent.contains(false)
                        ? 'Chat request sent'
                        : 'Request to chat',
                    enabled: !_busy && !_sent.contains(false),
                    onPressed: () => _request(person.id, mate: false),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton(
                    onPressed: _busy || _sent.contains(true)
                        ? null
                        : () => _request(person.id, mate: true),
                    child: Text(
                      _sent.contains(true)
                          ? 'Mate request sent'
                          : 'Send mate request',
                    ),
                  ),
                  const FieldLabel('Photos'),
                  if (_photos == null)
                    OutlinedButton(
                      onPressed: _photos != null
                          ? null
                          : () {
                              final future = AppProvider.read(
                                context,
                              ).social!.photos(person.id);
                              setState(() {
                                _photos = future;
                              });
                            },
                      child: const Text('View photos'),
                    ),
                  if (_photos != null) LivePhotoGrid(future: _photos!),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => _profileSafety(
                          context,
                          person.id,
                          block: true,
                          returnTo: AppScreen.explore,
                        ),
                        child: const Text('Block'),
                      ),
                      TextButton(
                        onPressed: () => _profileSafety(
                          context,
                          person.id,
                          block: false,
                          returnTo: AppScreen.explore,
                        ),
                        child: const Text('Report'),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class LivePhotoGrid extends StatelessWidget {
  const LivePhotoGrid({super.key, required this.future});
  final Future<List<String>> future;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) return _LoadError(snapshot.error);
      final photos = snapshot.data;
      if (photos == null) {
        return const Center(child: CircularProgressIndicator());
      }
      if (photos.isEmpty) return const Text('No photos to show yet');
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        crossAxisSpacing: 6,
        mainAxisSpacing: 6,
        children: [
          for (final photo in photos)
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                photo,
                fit: BoxFit.cover,
                cacheWidth: 400,
                errorBuilder: (_, _, _) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
        ],
      );
    },
  );
}

class _LiveList<T> extends StatelessWidget {
  const _LiveList({
    super.key,
    required this.future,
    required this.onRefresh,
    required this.empty,
    required this.row,
    this.include,
    this.header,
  });

  final Future<List<T>>? future;
  final Future<void> Function() onRefresh;
  final String empty;
  final Widget Function(T) row;
  final bool Function(T)? include;
  final Widget Function(List<T>)? header;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: future,
    builder: (context, snapshot) {
      final all = snapshot.data;
      final result = include == null ? all : all?.where(include!).toList();
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          children: [
            if (snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator(),
            if (snapshot.hasError) ...[
              _LoadError(snapshot.error),
              TextButton(onPressed: onRefresh, child: const Text('Try again')),
            ] else if (result != null) ...[
              if (header != null) header!(result),
              if (result.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(empty),
                )
              else
                for (final item in result) row(item),
            ],
          ],
        ),
      );
    },
  );
}

class _LoadError extends StatelessWidget {
  const _LoadError(this.error);
  final Object? error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      error is TetcheApiException
          ? (error as TetcheApiException).message
          : 'Could not load this right now.',
      style: const TextStyle(color: AppColors.muted),
    ),
  );
}
