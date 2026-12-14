import 'package:flutter/material.dart';
import 'package:tetche/controllers/app_controller.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/providers/app_provider.dart';
import 'package:tetche/services/tetche_api.dart';
import 'package:tetche/views/screens/live_social_screens.dart';
import 'package:tetche/views/widgets/tetche_widgets.dart';

class MeScreen extends StatelessWidget {
  const MeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    if (controller.isLive) return const _LiveMeScreen();
    final state = controller.state;
    final profilePhoto = controller.profilePhoto;
    return TetcheBody(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'my profile',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              TextButton(
                onPressed: () => controller.go(AppScreen.editProfile),
                child: const Text('Edit'),
              ),
            ],
          ),
          InkWell(
            onTap: () => controller.go(AppScreen.visibility),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.canvas,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(Icons.visibility_outlined, size: 19),
                  SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Visibility and privacy settings',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => _editRecoveryEmail(context, controller, state),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.softCobalt,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.alternate_email_rounded, size: 19),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      state.recoveryEmail.isEmpty
                          ? 'Add recovery email'
                          : state.recoveryEmail,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Center(
            child: PersonAvatar(
              tone: 2,
              size: 112,
              photo: profilePhoto == null ? null : MemoryImage(profilePhoto),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            state.initials,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _stat(
                '${12 + state.mateAccessIds.length}',
                'mates',
                () => controller.go(AppScreen.chats),
              ),
              _stat('${state.postCount}', 'posts', null),
              _stat(
                '${(3 - state.dismissedRequestIds.length).clamp(0, 3)}',
                'new requests',
                () => controller.go(AppScreen.requests),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              state.bio,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                controller.addPhotoPost();
                showPrototypeMessage(context, 'Demo photo post added');
              },
              icon: const Icon(Icons.add_a_photo_outlined),
              label: const Text('Share a photo'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.cobalt,
                side: const BorderSide(color: AppColors.cobalt),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const FieldLabel('Photos'),
          GridView.count(
            primary: false,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            padding: EdgeInsets.zero,
            children: List.generate(
              state.postCount,
              (index) => Container(
                decoration: BoxDecoration(
                  color: index.isEven
                      ? AppColors.softYellow
                      : AppColors.softCobalt,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  index.isEven
                      ? Icons.landscape_outlined
                      : Icons.auto_awesome_outlined,
                  color: index.isEven ? AppColors.ink : AppColors.cobalt,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label, VoidCallback? tap) => Expanded(
    child: InkWell(
      onTap: tap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _editRecoveryEmail(
    BuildContext context,
    AppController controller,
    AppState state,
  ) async {
    var email = state.recoveryEmail;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Recovery email'),
        content: TextFormField(
          initialValue: email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          onChanged: (value) => email = value,
          decoration: const InputDecoration(
            hintText: 'you@example.com',
            helperText: 'Used only if you lose access to your number.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              controller.setRecoveryEmail(email);
              Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _LiveMeScreen extends StatefulWidget {
  const _LiveMeScreen();
  @override
  State<_LiveMeScreen> createState() => _LiveMeScreenState();
}

class _LiveMeScreenState extends State<_LiveMeScreen> {
  Future<List<String>>? _photos;
  bool _active = false;
  bool _posting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppProvider.watch(context);
    final active = controller.state.screen == AppScreen.me;
    if (active && !_active && controller.accountId != null) {
      _photos = controller.social!.photos(controller.accountId!);
    }
    _active = active;
  }

  Future<void> _post() async {
    if (_posting) return;
    final controller = AppProvider.read(context);
    setState(() => _posting = true);
    try {
      final shared = await pickAndSharePhoto(context);
      if (mounted && shared && controller.accountId != null) {
        final photos = controller.social!.photos(
          controller.accountId!,
          refresh: true,
        );
        setState(() {
          _photos = photos;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not share the photo.',
        );
      }
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    final photo = controller.profilePhoto;
    return TetcheBody(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'my profile',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                onPressed: () => controller.go(AppScreen.editProfile),
                child: const Text('Edit'),
              ),
              IconButton.filledTonal(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => controller.go(AppScreen.visibility),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              ProfilePortrait(
                size: 90,
                photo: photo == null ? null : MemoryImage(photo),
                url: controller.avatarUrl,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.initials,
                      style: const TextStyle(
                        fontSize: 32,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        child: Text(
                          state.visible
                              ? 'Nearby sees ${state.initials}'
                              : 'Invisible nearby',
                          style: const TextStyle(
                            color: AppColors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              for (final link in [
                (AppScreen.chats, Icons.chat_bubble_outline_rounded, 'Chats'),
                (AppScreen.requests, Icons.person_add_alt, 'Requests'),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.softCobalt,
                      ),
                      onPressed: () => controller.go(link.$1),
                      icon: Icon(link.$2, size: 17),
                      label: Text(link.$3),
                    ),
                  ),
                ),
            ],
          ),
          if (state.bio.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text(
                state.bio,
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            onPressed: _posting ? null : _post,
            icon: const Icon(Icons.photo_camera_outlined, size: 20),
            label: Text(_posting ? 'Sharing…' : 'Share a photo'),
          ),
          const SizedBox(height: 20),
          const Text(
            'Photos',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const Divider(height: 18),
          if (_photos != null) LivePhotoGrid(future: _photos!),
        ],
      ),
    );
  }
}

class VisibilityScreen extends StatefulWidget {
  const VisibilityScreen({super.key});
  @override
  State<VisibilityScreen> createState() => _VisibilityScreenState();
}

class _VisibilityScreenState extends State<VisibilityScreen> {
  bool _enablingNotifications = false;

  Future<void> _enableNotifications() async {
    if (_enablingNotifications) return;
    final controller = AppProvider.read(context);
    setState(() => _enablingNotifications = true);
    try {
      await controller.enableNotifications();
      if (mounted) showPrototypeMessage(context, 'Notifications are enabled.');
    } on Exception catch (error) {
      if (mounted) {
        showPrototypeMessage(
          context,
          error is TetcheApiException
              ? error.message
              : 'Could not enable notifications right now.',
        );
      }
    } finally {
      if (mounted) setState(() => _enablingNotifications = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    final state = controller.state;
    final photo = controller.profilePhoto;
    return TetchePage(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 18),
        children: [
          Row(
            children: [
              BackButton(onPressed: () => controller.go(AppScreen.me)),
              const SizedBox(width: 6),
              const Text(
                'settings',
                style: TextStyle(
                  fontSize: 30,
                  letterSpacing: -1,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.softCobalt,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                ProfilePortrait(
                  size: 46,
                  photo: photo == null ? null : MemoryImage(photo),
                  url: controller.avatarUrl,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.visible
                            ? 'You’re visible nearby'
                            : 'You’re invisible',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        state.visible
                            ? 'Your nearby label is ${state.initials}'
                            : 'You can still browse nearby profiles.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const FieldLabel('ON EXPLORE'),
          SettingRow(
            title: 'Show me on Explore',
            copy: 'Turn off to go invisible',
            value: state.visible,
            onChanged: (_) async {
              try {
                await controller.toggleVisible();
              } on TetcheApiException catch (error) {
                if (context.mounted) {
                  showPrototypeMessage(context, error.message);
                }
              }
            },
          ),
          if (!controller.isLive) ...[
            SettingRow(
              title: 'Show my age',
              copy: 'Next to your initials',
              value: state.showAge,
              onChanged: (_) => controller.toggleShowAge(),
            ),
            SettingRow(
              title: 'Show when I’m active',
              copy: 'A green dot for connects',
              value: state.showActive,
              onChanged: (_) => controller.toggleShowActive(),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 15),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Distance shown',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Always rough, like ~200 m. Never exact.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Rough only',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.cobalt,
                    ),
                  ),
                ],
              ),
            ),
            const FieldLabel('PHOTOS & SAFETY'),
            SettingRow(
              title: 'Hide me from my contacts',
              copy: 'People in your phonebook won’t see you',
              value: state.hideContacts,
              onChanged: (_) => controller.toggleHideContacts(),
            ),
            SettingRow(
              title: 'Notify on screenshots',
              copy: 'In chats and private photos',
              value: state.screenshotAlerts,
              onChanged: (_) => controller.toggleScreenshotAlerts(),
            ),
          ],
          if (controller.isLive) ...[
            const FieldLabel('NOTIFICATIONS'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.notifications_outlined),
              title: Text(
                _enablingNotifications
                    ? 'Enabling notifications…'
                    : 'Enable notifications',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _enablingNotifications ? null : _enableNotifications,
            ),
            const FieldLabel('PRIVACY'),
          ],
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: () => controller.isLive
                ? _showLiveBlocks(context, controller)
                : _showBlockedPeople(context),
            title: const Text(
              'Blocked people',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            trailing: controller.isLive
                ? const Icon(Icons.chevron_right_rounded)
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [Text('2'), Icon(Icons.chevron_right_rounded)],
                  ),
          ),
          const Divider(),
          const FieldLabel('ACCOUNT'),
          TextButton(
            onPressed: () async {
              if (!controller.isLive) {
                return controller.go(AppScreen.phone);
              }
              try {
                await controller.reset();
              } on Exception {
                if (context.mounted) {
                  showPrototypeMessage(
                    context,
                    'Could not sign out. Try again.',
                  );
                }
              }
            },
            child: const Text(
              'Log out',
              style: TextStyle(
                color: AppColors.cobalt,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          TextButton(
            onPressed: () => _confirmDelete(context, controller),
            child: const Text(
              'Delete account',
              style: TextStyle(
                color: Colors.redAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showLiveBlocks(
    BuildContext context,
    AppController controller,
  ) async {
    try {
      final blocked = await controller.social!.blocked();
      if (!context.mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(18),
            children: [
              const PageTitle('blocked people', compact: true),
              if (blocked.isEmpty) const Text('You haven’t blocked anyone.'),
              for (final person in blocked)
                ListTile(
                  leading: PersonAvatar(
                    person: person,
                    size: 42,
                    showLabel: false,
                  ),
                  title: Text(person.initials),
                  trailing: TextButton(
                    onPressed: () async {
                      try {
                        await controller.social!.unblock(person.id);
                        if (sheet.mounted) Navigator.pop(sheet);
                      } on TetcheApiException catch (error) {
                        if (context.mounted) {
                          showPrototypeMessage(context, error.message);
                        }
                      }
                    },
                    child: const Text('Unblock'),
                  ),
                ),
            ],
          ),
        ),
      );
    } on TetcheApiException catch (error) {
      if (context.mounted) showPrototypeMessage(context, error.message);
    }
  }

  void _showBlockedPeople(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => const SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18, 0, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'blocked people',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: PersonAvatar(tone: 5, size: 44),
                title: Text('D.'),
                subtitle: Text('Blocked 3 weeks ago'),
                trailing: Text('Unblock'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: PersonAvatar(tone: 6, size: 44),
                title: Text('K.'),
                subtitle: Text('Blocked 2 months ago'),
                trailing: Text('Unblock'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    AppController controller,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          controller.isLive ? 'Delete account?' : 'Delete demo account?',
        ),
        content: Text(
          controller.isLive
              ? 'Your Tetche profile, photos and conversations will be deleted.'
              : 'This clears the locally saved demo state and restarts onboarding.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: Text(controller.isLive ? 'Delete account' : 'Delete demo'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      try {
        await controller.deleteAccount();
      } on TetcheApiException catch (error) {
        if (context.mounted) showPrototypeMessage(context, error.message);
      }
    }
  }
}
