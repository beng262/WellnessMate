import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/look_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import '../auth/auth_repository.dart';
import '../profile/profile_repository.dart';

/// The settings drawer that slides in from the burger icon on the home
/// screen: the axolotl at the top, then white cards of settings, each with
/// a coloured icon, like the facts on the profile card.
class SettingsDrawer extends ConsumerWidget {
  const SettingsDrawer({super.key});

  // The same soft colours as the profile card's facts.
  static const _orange = Color(0xFFFF8A5B);
  static const _pink = Color(0xFFFF6FA0);
  static const _purple = Color(0xFF8B7CF6);
  static const _green = Color(0xFF2FBF98);
  static const _amber = Color(0xFFF5A524);
  static const _slate = Color(0xFF7D8BA6);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final theme = ref.watch(lookSettingsProvider).theme;
    final danger = Theme.of(context).colorScheme.error;

    void open(String route) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push(route);
    }

    void openLink(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

    return Drawer(
      width: math.min(MediaQuery.sizeOf(context).width * 0.84, 340),
      backgroundColor: wm.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topRight: Radius.circular(28), bottomRight: Radius.circular(28)),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          children: [
            _PetCard(
              petName: profile?.petName ?? '',
              subtitle: profile == null ? '' : '${profile.name} · ${profile.morph.label}',
              avatar: AxoPortrait(
                morph: profile?.morph ?? AxoMorph.mist,
                outfit: profile?.outfit ?? AxoOutfit.none,
                size: 64,
                background: wm.foam,
              ),
              onTap: () => open(Routes.pet),
            ),
            const _Heading('Together'),
            _Group(
              children: [
                _Row(icon: Icons.diversity_1_rounded, tint: _pink, label: 'Friends', onTap: () => open(Routes.friends)),
                _Row(
                  icon: Icons.storefront_rounded,
                  vector: WmIcon.shop,
                  tint: _orange,
                  label: 'Market',
                  onTap: () => open(Routes.market),
                ),
                _Row(icon: Icons.air_rounded, tint: _green, label: 'Breathe', onTap: () => open(Routes.breathe)),
                _Row(icon: Icons.timer_rounded, tint: _amber, label: 'Focus timer', onTap: () => open(Routes.focus)),
              ],
            ),
            const _Heading('Look'),
            _Group(
              children: [
                _Row(
                  icon: Icons.palette_rounded,
                  tint: _purple,
                  label: 'Theme',
                  detail: _ThemeDot(theme: theme),
                  onTap: () => open(Routes.theme),
                ),
                _Row(
                  icon: Icons.spa_rounded,
                  tint: _green,
                  label: 'Comfort',
                  detail: Text('Calm, focus', style: wmText(13, wm.pale)),
                  onTap: () => open(Routes.comfort),
                ),
              ],
            ),
            const _Heading('Account'),
            _Group(
              children: [
                _Row(
                  icon: Icons.shield_rounded,
                  tint: wm.deep,
                  label: 'Your data',
                  onTap: () => open(Routes.account),
                ),
                _Row(
                  icon: Icons.description_rounded,
                  tint: _amber,
                  label: 'Terms of Service',
                  external: true,
                  onTap: () => openLink(AppConfig.termsUrl),
                ),
                _Row(
                  icon: Icons.lock_rounded,
                  tint: _green,
                  label: 'Privacy Policy',
                  external: true,
                  onTap: () => openLink(AppConfig.privacyPolicyUrl),
                ),
                _Row(
                  icon: Icons.info_rounded,
                  tint: _slate,
                  label: 'Licenses',
                  onTap: () => showLicensePage(context: context, applicationName: 'WellnessMate'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _Group(
              children: [
                _Row(
                  icon: Icons.logout_rounded,
                  tint: danger,
                  label: 'Log out',
                  labelColor: danger,
                  chevron: false,
                  onTap: () {
                    Navigator.of(context).pop();
                    ref.read(authRepositoryProvider).signOut();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The axolotl at the top: opens Pet & Me.
class _PetCard extends StatelessWidget {
  const _PetCard({required this.petName, required this.subtitle, required this.avatar, required this.onTap});

  final String petName;
  final String subtitle;
  final Widget avatar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: 'Pet & Me: $petName',
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            child: Row(
              children: [
                avatar,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(petName, maxLines: 1, overflow: TextOverflow.ellipsis, style: wmTitle(20, wm.deep)),
                      const SizedBox(height: 2),
                      Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: wmText(13, wm.pale)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(12)),
                  child: Text('Pet & Me', style: wmText(12, wm.deep, bold: true)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
      child: Semantics(
        header: true,
        child: Text(text, style: wmText(14, Colors.white, bold: true)),
      ),
    );
  }
}

/// A white card of rows with thin lines between them.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, indent: 60, color: wm.track),
            child,
          ],
        ],
      ),
    );
  }
}

/// One setting: a soft coloured icon, the name, and where it goes.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.tint,
    required this.label,
    required this.onTap,
    this.detail,
    this.labelColor,
    this.chevron = true,
    this.external = false,
    this.vector,
  });

  final IconData icon;

  /// Drawn instead of [icon] where the app has its own, like the market's.
  final WmIcon? vector;
  final Color tint;
  final String label;
  final VoidCallback onTap;
  final Widget? detail;
  final Color? labelColor;
  final bool chevron;

  /// Opens outside the app, so it shows a different arrow.
  final bool external;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: external ? '$label, opens in your browser' : label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 54,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  alignment: Alignment.center,
                  child: vector == null
                      ? Icon(icon, size: 19, color: tint)
                      : VectorIcon(vector!, size: 19, color: tint),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: wmText(16, labelColor ?? wm.deep),
                  ),
                ),
                ?detail,
                if (chevron)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      external ? Icons.open_in_new_rounded : Icons.chevron_right_rounded,
                      size: external ? 18 : 24,
                      color: wm.base,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The current theme's colour and name, beside Theme.
class _ThemeDot extends StatelessWidget {
  const _ThemeDot({required this.theme});

  final AppColorTheme theme;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(theme.label.split(' ').first, style: wmText(13, wm.pale)),
        const SizedBox(width: 6),
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [theme.primary, theme.secondary]),
            shape: BoxShape.circle,
          ),
        ),
      ],
    );
  }
}
