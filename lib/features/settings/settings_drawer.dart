import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import '../auth/auth_repository.dart';

/// The settings drawer that slides in from the burger icon on the home screen.
class SettingsDrawer extends ConsumerWidget {
  const SettingsDrawer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;

    void open(String route) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push(route);
    }

    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.75,
      backgroundColor: wm.base,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.only(topRight: Radius.circular(20), bottomRight: Radius.circular(20)),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: Image.asset('images/mlogo.png', width: 70, height: 70, semanticLabel: 'WellnessMate')),
              const _Heading('Profile'),
              _DrawerRow(
                label: 'Pet & Me',
                tall: true,
                logo: 'images/blogo.png',
                onTap: () => open(Routes.pet),
              ),
              _DrawerRow(label: 'Shop', onTap: () => open(Routes.shop)),
              const _Heading('Preferences'),
              _DrawerRow(label: 'Theme', onTap: () => open(Routes.theme)),
              const _Heading('Account'),
              _DrawerRow(label: 'Application Data', onTap: () => open(Routes.account)),
              _DrawerRow(
                label: 'Terms of Service',
                onTap: () => launchUrl(AppConfig.termsUrl, mode: LaunchMode.externalApplication),
              ),
              _DrawerRow(
                label: 'Privacy Policy',
                onTap: () => launchUrl(AppConfig.privacyPolicyUrl, mode: LaunchMode.externalApplication),
              ),
              _DrawerRow(
                label: 'Licenses',
                onTap: () => showLicensePage(context: context, applicationName: 'WellnessMate'),
              ),
              const SizedBox(height: 40),
              _DrawerRow(
                label: 'Logout',
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(authRepositoryProvider).signOut();
                },
              ),
            ],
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
      padding: const EdgeInsets.only(top: 20, bottom: 14),
      child: Semantics(
        header: true,
        child: Text(text, textAlign: TextAlign.center, style: wmText(20, Colors.white)),
      ),
    );
  }
}

/// A light pill with a label and the small arrow. [tall] is the big one with
/// a logo, used for Pet & Me.
class _DrawerRow extends StatelessWidget {
  const _DrawerRow({required this.label, required this.onTap, this.tall = false, this.logo});

  final String label;
  final VoidCallback onTap;
  final bool tall;
  final String? logo;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final height = tall ? 70.0 : 30.0;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // The pill is 30 high, the tap area a finger-friendly 40.
        child: SizedBox(
          height: tall ? 70 : 40,
          child: Center(
            child: Container(
              height: height,
              decoration: BoxDecoration(color: wm.soft, borderRadius: BorderRadius.circular(20)),
              padding: const EdgeInsets.only(left: 10, right: 20),
              child: Row(
                children: [
                  if (logo != null) ...[
                    Image.asset(logo!, width: 48, height: 48),
                    const SizedBox(width: 10),
                  ],
                  Text(label, style: wmText(16, Colors.white)),
                  const Spacer(),
                  Image.asset('images/sarrow.png', width: 24, height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
