import 'package:flutter/material.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    final incoming = [people[3], people[1], people[2]]
        .where((person) => !state.dismissedRequestIds.contains(person.id))
        .toList();
    final sentIds = {...state.chatRequestIds, ...state.mateRequestIds};
    final sent = people
        .where((person) => sentIds.contains(person.id))
        .where((person) => !state.dismissedRequestIds.contains(person.id))
        .toList();
    final visibleRequests = state.requestTab == 'received' ? incoming : sent;
    return TetcheBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 12, bottom: 18),
            child: Text(
              'requests',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
              ),
            ),
          ),
          Container(
            height: 44,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Row(
              children: [
                _tab(
                  context,
                  'received',
                  'Received · ${incoming.length}',
                  state.requestTab,
                ),
                _tab(
                  context,
                  'sent',
                  'Sent · ${sent.length}',
                  state.requestTab,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.separated(
              itemCount: visibleRequests.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.line),
              itemBuilder: (context, index) => _RequestCard(
                key: ValueKey(
                  '${state.requestTab}-${visibleRequests[index].id}',
                ),
                person: visibleRequests[index],
                index: index,
                sent: state.requestTab == 'sent',
                kind: state.requestTab == 'sent'
                    ? state.chatRequestIds.contains(visibleRequests[index].id)
                          ? 'chat'
                          : 'mate'
                    : index.isEven
                    ? 'chat'
                    : 'mate',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    String id,
    String label,
    String selected,
  ) => Expanded(
    child: FilledButton(
      onPressed: () => AppProvider.read(context).setRequestTab(id),
      style: FilledButton.styleFrom(
        elevation: 0,
        backgroundColor: selected == id ? AppColors.white : Colors.transparent,
        foregroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ),
  );
}

class _RequestCard extends StatefulWidget {
  const _RequestCard({
    super.key,
    required this.person,
    required this.index,
    required this.sent,
    required this.kind,
  });
  final Person person;
  final int index;
  final bool sent;
  final String kind;

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _remove = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );
  late final Animation<double> _turn = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 0.0,
        end: -.012,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 28,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: -.012,
        end: .018,
      ).chain(CurveTween(curve: Curves.easeInCubic)),
      weight: 72,
    ),
  ]).animate(_remove);
  late final Animation<Offset> _slide =
      Tween(begin: Offset.zero, end: const Offset(1.18, .08)).animate(
        CurvedAnimation(
          parent: _remove,
          curve: const Interval(.18, 1, curve: Curves.easeInCubic),
        ),
      );
  late final Animation<double> _fade = Tween(begin: 1.0, end: 0.0).animate(
    CurvedAnimation(
      parent: _remove,
      curve: const Interval(.48, .88, curve: Curves.easeInCubic),
    ),
  );
  late final Animation<double> _collapse = Tween(begin: 1.0, end: 0.0).animate(
    CurvedAnimation(
      parent: _remove,
      curve: const Interval(.66, 1, curve: Curves.easeInOutCubic),
    ),
  );

  bool _removing = false;

  @override
  void dispose() {
    _remove.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_removing) return;
    setState(() => _removing = true);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!reduceMotion) await _remove.forward();
    if (!mounted) return;
    AppProvider.read(context).dismissRequest(widget.person.id);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.read(context);
    return SizeTransition(
      sizeFactor: _collapse,
      axisAlignment: -1,
      child: SlideTransition(
        position: _slide,
        child: RotationTransition(
          turns: _turn,
          alignment: Alignment.centerLeft,
          child: FadeTransition(
            opacity: _fade,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PersonAvatar(person: widget.person, size: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.person.initials}  ${widget.person.age}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${widget.person.distance} away · ${widget.index == 0
                              ? '5 min'
                              : widget.index == 1
                              ? '22 min'
                              : '1 h'} ago',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            widget.kind == 'chat'
                                ? 'Chat request'
                                : 'Mate request',
                            style: const TextStyle(
                              color: AppColors.cobalt,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (!widget.sent && widget.index != 1)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              widget.index == 0
                                  ? '“saw you at Third Wave, is that a sketchbook?”'
                                  : '“need a study buddy for DSA, you in?”',
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.35,
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _removing ? null : _dismiss,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 160),
                                  child: _removing
                                      ? const SizedBox(
                                          key: ValueKey('removing'),
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : Text(
                                          widget.sent ? 'Cancel' : 'Not now',
                                          key: const ValueKey('label'),
                                        ),
                                ),
                              ),
                            ),
                            if (!widget.sent) ...[
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  onPressed: _removing
                                      ? null
                                      : () => widget.kind == 'chat'
                                            ? controller.acceptChatRequest(
                                                widget.person.id,
                                              )
                                            : controller.acceptMateRequest(
                                                widget.person.id,
                                              ),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.cobalt,
                                  ),
                                  child: const Text('Accept'),
                                ),
                              ),
                            ] else
                              const Expanded(
                                child: Center(
                                  child: Text(
                                    'Pending',
                                    style: TextStyle(
                                      color: AppColors.muted,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});
  static const rows = [
    ('rk', 'now', 'typing', '2'),
    ('an', '12m', 'yes it is! drawing the café 😄', '1'),
    ('ks', '1h', 'You: haha see you at 7 then', ''),
    ('ir', 'Tue', 'Sent a photo', ''),
    ('do', 'Mon', 'You: we need a keeper for sunday', ''),
    ('mj', '12 Nov', 'that podcast was so good', ''),
  ];

  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final filteredRows = ChatsScreen.rows.where((row) {
      final search = query.trim().toLowerCase();
      return personById(row.$1).initials.toLowerCase().contains(search) ||
          row.$3.toLowerCase().contains(search);
    }).toList();
    return TetcheBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'chats',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                ),
              ),
              RoundIconButton(
                icon: Icons.add_a_photo_outlined,
                onPressed: () {
                  controller.addPhotoPost();
                  showPrototypeMessage(context, 'Demo photo post added');
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            onChanged: (value) => setState(() => query = value),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search_rounded),
              hintText: 'Search your connects',
            ),
          ),
          const FieldLabel('NEW CONNECTS'),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final person = people[index + 3 > 6 ? 0 : index + 3];
                return InkWell(
                  onTap: () => controller.openChat(person.id),
                  child: Column(
                    children: [
                      PersonAvatar(person: person, size: 55, showLabel: false),
                      const SizedBox(height: 7),
                      Text(
                        person.initials,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.separated(
              itemCount: filteredRows.length,
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: AppColors.line),
              itemBuilder: (context, index) {
                final row = filteredRows[index];
                final person = personById(row.$1);
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 5),
                  onTap: () => controller.openChat(person.id),
                  leading: PersonAvatar(
                    person: person,
                    size: 50,
                    showLabel: false,
                  ),
                  title: Text(
                    person.initials,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    row.$3,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        row.$2,
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.muted,
                        ),
                      ),
                      if (row.$4.isNotEmpty)
                        CircleAvatar(
                          radius: 9,
                          backgroundColor: AppColors.cobalt,
                          child: Text(
                            row.$4,
                            style: const TextStyle(
                              fontSize: 9,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final person = personById(controller.state.profileId);
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    onPressed: () => controller.go(AppScreen.chats),
                  ),
                  const SizedBox(width: 8),
                  PersonAvatar(person: person, size: 44, showLabel: false),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.initials,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const Text(
                          'nearby · active now',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.more_horiz_rounded,
                    onPressed: () => _showChatSafety(context, person),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.line),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Center(
                    child: Text(
                      'You connected today',
                      style: TextStyle(fontSize: 10, color: AppColors.muted),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: AppColors.softYellow,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'You were ${person.distance} apart. Meet in public places first.',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (person.id == 'rk') ...const [
                    _Bubble(
                      'hey! is that a sketchbook I saw at the window seat?',
                    ),
                    _Bubble('haha yes, guilty', sent: true),
                    _Bubble(
                      'drawing the café, look\n\n        ◒\n',
                      photo: true,
                    ),
                    _Bubble(
                      'that is SO good. you should post more of these',
                      sent: true,
                    ),
                  ],
                  ...controller.state.messages.map(
                    (message) => _Bubble(message, sent: true),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: ['coffee this week?', 'haha', 'where are you now?']
                    .map(
                      (label) => Padding(
                        padding: const EdgeInsets.only(right: 7),
                        child: ActionChip(
                          label: Text(label),
                          onPressed: () {
                            controller.sendMessage(label);
                          },
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                12,
                8,
                12,
                12 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () {
                      controller.sendMessage('📷 Photo shared');
                      showPrototypeMessage(context, 'Demo photo shared');
                    },
                    icon: const Icon(Icons.add_circle_outline_rounded),
                  ),
                  Expanded(
                    child: TextField(
                      controller: input,
                      decoration: InputDecoration(
                        hintText: 'Message ${person.initials}',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: () {
                      controller.sendMessage(input.text);
                      input.clear();
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.cobalt,
                    ),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showChatSafety(BuildContext context, Person person) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.person_remove_outlined),
              title: Text('Unmatch ${person.initials}'),
              onTap: () {
                Navigator.pop(sheetContext);
                AppProvider.read(context).go(AppScreen.chats);
                showPrototypeMessage(context, 'Demo chat moved to archive');
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Block profile'),
              onTap: () {
                Navigator.pop(sheetContext);
                AppProvider.read(context).go(AppScreen.chats);
                showPrototypeMessage(context, 'Profile blocked in this demo');
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_outlined),
              title: const Text('Report conversation'),
              onTap: () {
                Navigator.pop(sheetContext);
                showPrototypeMessage(context, 'Report saved for review');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.text, {this.sent = false, this.photo = false});
  final String text;
  final bool sent, photo;
  @override
  Widget build(BuildContext context) => Align(
    alignment: sent ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * .74,
      ),
      decoration: BoxDecoration(
        color: sent
            ? AppColors.cobalt
            : photo
            ? AppColors.softYellow
            : AppColors.canvas,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(sent ? 16 : 4),
          bottomRight: Radius.circular(sent ? 4 : 16),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          height: 1.35,
          color: sent ? AppColors.white : AppColors.ink,
        ),
      ),
    ),
  );
}
