import 'package:flutter/material.dart';
import 'package:tetche/core/app_theme.dart';
import 'package:tetche/models/app_state.dart';
import 'package:tetche/models/person.dart';
import 'package:tetche/providers/app_provider.dart';

class TetcheWordmark extends StatelessWidget {
  const TetcheWordmark({super.key, this.width = 82, this.onDark = false});
  final double width;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Image.asset(
    onDark
        ? 'assets/tetche-wordmark-dark-mode.png'
        : 'assets/tetche-wordmark-light-accent.png',
    width: width,
    filterQuality: FilterQuality.high,
  );
}

class TetchePage extends StatelessWidget {
  const TetchePage({
    super.key,
    required this.child,
    this.padding = TetcheBody.defaultPadding,
    this.background = AppColors.white,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color background;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: background,
    resizeToAvoidBottomInset: true,
    body: SafeArea(
      bottom: false,
      child: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 280),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: Padding(
          key: ValueKey(AppProvider.watch(context).state.screen),
          padding: padding,
          child: child,
        ),
      ),
    ),
  );
}

class TetcheBody extends StatelessWidget {
  const TetcheBody({
    super.key,
    required this.child,
    this.padding = defaultPadding,
  });

  static const defaultPadding = EdgeInsets.fromLTRB(22, 14, 22, 24);

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Padding(padding: padding, child: child),
  );
}

class FormTopBar extends StatelessWidget {
  const FormTopBar({super.key, required this.backTo, this.step});
  final AppScreen backTo;
  final String? step;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        RoundIconButton(
          icon: Icons.arrow_back_rounded,
          onPressed: () => AppProvider.read(context).go(backTo),
        ),
        if (step != null)
          Text(
            step!,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: AppColors.muted,
            ),
          )
        else
          const SizedBox(width: 42),
      ],
    ),
  );
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.dot = false,
    this.background = AppColors.white,
    this.foreground = AppColors.ink,
  });
  final IconData icon;
  final VoidCallback onPressed;
  final bool dot;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      IconButton.filledTonal(
        onPressed: onPressed,
        style: IconButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          minimumSize: const Size(42, 42),
          side: const BorderSide(color: AppColors.line),
        ),
        icon: Icon(icon, size: 20),
      ),
      if (dot)
        const Positioned(
          right: 2,
          top: 2,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.cobalt,
              shape: BoxShape.circle,
            ),
            child: SizedBox(width: 7, height: 7),
          ),
        ),
    ],
  );
}

class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.copy, this.compact = false});
  final String title;
  final String? copy;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      top: compact ? 10 : 30,
      bottom: copy == null ? 22 : 26,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: compact ? 34 : 42,
            height: .96,
            letterSpacing: -1.7,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (copy != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              copy!,
              style: const TextStyle(
                fontSize: 14,
                height: 1.45,
                color: AppColors.muted,
              ),
            ),
          ),
      ],
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.enabled = true,
    this.yellow = false,
  });
  final String label;
  final VoidCallback onPressed;
  final bool enabled;
  final bool yellow;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: 56,
    child: FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: yellow ? AppColors.yellow : AppColors.cobalt,
        foregroundColor: yellow ? AppColors.ink : AppColors.white,
        disabledBackgroundColor: AppColors.line,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label),
          const SizedBox(width: 10),
          const Icon(Icons.arrow_forward_rounded, size: 18),
        ],
      ),
    ),
  );
}

class FieldLabel extends StatelessWidget {
  const FieldLabel(this.label, {super.key, this.trailing});
  final String label;
  final String? trailing;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        ),
        if (trailing != null)
          Text(
            trailing!,
            style: const TextStyle(fontSize: 11, color: AppColors.muted),
          ),
      ],
    ),
  );
}

class TetcheChip extends StatelessWidget {
  const TetcheChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    showCheckmark: false,
    labelStyle: TextStyle(
      color: selected ? AppColors.white : AppColors.ink,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
    selectedColor: AppColors.cobalt,
    backgroundColor: AppColors.white,
    side: BorderSide(color: selected ? AppColors.cobalt : AppColors.line),
    shape: const StadiumBorder(),
    visualDensity: VisualDensity.compact,
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
  );
}

class PersonAvatar extends StatelessWidget {
  const PersonAvatar({
    super.key,
    this.person,
    this.tone = 1,
    this.size = 64,
    this.label,
    this.photo,
    this.photoUrl,
    this.showLabel = true,
  });
  final Person? person;
  final int tone;
  final double size;
  final String? label;
  final ImageProvider? photo;
  final String? photoUrl;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final text = label ?? person?.initials;
    final url = photoUrl ?? person?.avatarUrl;
    final image = photo ?? (url == null ? null : NetworkImage(url));
    final placeholder = ColoredBox(
      color: (person?.tone ?? tone).isEven
          ? AppColors.canvas
          : AppColors.softCobalt,
      child: Center(
        child: Icon(
          Icons.person_outline_rounded,
          size: size * .52,
          color: AppColors.cobalt,
        ),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: EdgeInsets.all(size * .045),
            decoration: BoxDecoration(
              color: AppColors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.ink.withValues(alpha: .07),
                  blurRadius: size * .18,
                  offset: Offset(0, size * .05),
                ),
              ],
            ),
            child: ClipOval(
              child: image != null
                  ? Image(
                      image: ResizeImage.resizeIfNeeded(
                        (size * MediaQuery.devicePixelRatioOf(context) * 1.5)
                            .ceil(),
                        null,
                        image,
                      ),
                      gaplessPlayback: true,
                      fit: BoxFit.cover,
                      width: size,
                      height: size,
                      frameBuilder: (context, child, frame, sync) {
                        if (sync) return child;
                        return AnimatedSwitcher(
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 160),
                          child: frame == null ? placeholder : child,
                        );
                      },
                      errorBuilder: (_, _, _) => placeholder,
                    )
                  : SizedBox.square(dimension: size, child: placeholder),
            ),
          ),
          if (showLabel && text != null)
            Positioned(
              left: size * .07,
              right: size * .07,
              bottom: -5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.white,
                    fontSize: (size * .16).clamp(9.0, 16.0).toDouble(),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ProfilePortrait extends StatelessWidget {
  const ProfilePortrait({super.key, required this.size, this.photo, this.url});
  final double size;
  final ImageProvider? photo;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final image = photo ?? (url == null ? null : NetworkImage(url!));
    final fallback = Center(
      child: Icon(
        Icons.person_outline_rounded,
        size: size * .48,
        color: AppColors.cobalt,
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * .25),
      child: ColoredBox(
        color: AppColors.softCobalt,
        child: SizedBox.square(
          dimension: size,
          child: image == null
              ? fallback
              : Image(
                  image: ResizeImage.resizeIfNeeded(
                    (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
                    null,
                    image,
                  ),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback,
                ),
        ),
      ),
    );
  }
}

class MainNav extends StatelessWidget {
  const MainNav({super.key, required this.active});
  final AppScreen active;
  @override
  Widget build(BuildContext context) {
    final controller = AppProvider.watch(context);
    const items = [
      (AppScreen.explore, Icons.radar_rounded, Icons.radar_rounded, 'Explore'),
      (
        AppScreen.requests,
        Icons.person_add_alt_1_outlined,
        Icons.person_add_alt_1,
        'Requests',
      ),
      (
        AppScreen.chats,
        Icons.mode_comment_outlined,
        Icons.mode_comment_rounded,
        'Chats',
      ),
      (AppScreen.me, Icons.person_outline_rounded, Icons.person_rounded, 'Me'),
    ];
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            for (final item in items)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: item.$1 == active,
                  child: InkWell(
                    onTap: () {
                      if (item.$1 != active) controller.go(item.$1);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (item.$1 == AppScreen.me)
                            Container(
                              padding: const EdgeInsets.all(1),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: active == item.$1
                                      ? AppColors.cobalt
                                      : AppColors.line,
                                ),
                              ),
                              child: PersonAvatar(
                                size: 24,
                                showLabel: false,
                                photoUrl: controller.avatarUrl,
                                photo: controller.profilePhoto == null
                                    ? null
                                    : MemoryImage(controller.profilePhoto!),
                              ),
                            )
                          else
                            SizedBox(
                              height: 28,
                              child: Icon(
                                active == item.$1 ? item.$3 : item.$2,
                                size: 23,
                                color: active == item.$1
                                    ? AppColors.cobalt
                                    : AppColors.muted,
                              ),
                            ),
                          const SizedBox(height: 2),
                          Text(
                            item.$4,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: active == item.$1
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: active == item.$1
                                  ? AppColors.cobalt
                                  : AppColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    required this.copy,
    required this.value,
    required this.onChanged,
  });
  final String title, copy;
  final bool value;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 15),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: AppColors.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(
                copy,
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeTrackColor: AppColors.cobalt,
        ),
      ],
    ),
  );
}

void showPrototypeMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
}
