import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/wm_palette.dart';
import '../../core/axo/axo_morph.dart';
import '../../core/widgets/feedback.dart';
import '../../core/axo/living_axo.dart';
import '../../core/widgets/text_prompt.dart';
import '../../core/widgets/wm.dart';
import '../../core/router/app_router.dart';
import '../auth/auth_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../shop/catalog.dart';

/// Pet & Me: your axolotl's name and colour, and your own name.
class PetScreen extends ConsumerWidget {
  const PetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final profile = switch (ref.watch(profileProvider)) {
      AsyncData(value: final UserProfile p) => p,
      _ => null,
    };

    void save(UserProfile updated) {
      final uid = ref.read(currentUidProvider);
      if (uid == null) return;
      ref
          .read(profileRepositoryProvider)
          .update(uid, updated)
          .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    }

    Future<void> rename({required bool pet}) async {
      if (profile == null) return;
      final name = await showTextPrompt(
        context,
        title: pet ? "Your axolotl's name" : 'Your name',
        initial: pet ? profile.petName : profile.name,
        maxLength: pet ? UserProfile.maxPetNameLength : UserProfile.maxNameLength,
        capitalization: TextCapitalization.words,
      );
      if (name != null) save(pet ? profile.copyWith(petName: name) : profile.copyWith(name: name));
    }

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
            children: [
              Row(
                children: [
                  BackArrowButton(onPressed: () => context.pop()),
                  const SizedBox(width: 8),
                  Text('Pet & Me', style: wmText(24, Colors.white, bold: true)),
                ],
              ),
              const SizedBox(height: 16),
              if (profile == null)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: CircularProgressIndicator(color: Colors.white)),
                )
              else ...[
                WhiteBox(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
                  child: Column(
                    children: [
                      LivingAxo(
                        morph: profile.morph,
                        outfit: profile.outfit,
                        height: 170,
                        floating: true,
                        semanticLabel: '${profile.petName}, your axolotl',
                      ),
                      const SizedBox(height: 12),
                      _NameRow(label: 'Name', value: profile.petName, onTap: () => rename(pet: true)),
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text('Colour', style: wmText(16, wm.base)),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final morph in AxoMorph.values)
                            if (owns(profile, itemForMorph(morph)))
                              _MorphChoice(
                                morph: morph,
                                selected: profile.morph == morph,
                                onTap: () => save(profile.copyWith(morph: morph)),
                              ),
                          _MoreChoice(onTap: () => context.push(Routes.shopTab(ShopTab.colours))),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: () => context.push(Routes.shopTab(ShopTab.hats)),
                          style: FilledButton.styleFrom(
                            backgroundColor: wm.deep,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                            textStyle: wmText(17, Colors.white, bold: true),
                          ),
                          child: Text('Dress up ${profile.petName}'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                WhiteBox(
                  padding: const EdgeInsets.all(16),
                  child: _NameRow(label: 'Your name', value: profile.name, onTap: () => rename(pet: false)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _NameRow extends StatelessWidget {
  const _NameRow({required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: '$label: $value. Change',
      excludeSemantics: true,
      child: Material(
        color: wm.foam,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Text(label, style: wmText(16, wm.base)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: wmText(18, wm.deep),
                  ),
                ),
                const SizedBox(width: 8),
                Image.asset('images/edit.png', width: 22, height: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Leads to more colours in the shop.
class _MoreChoice extends StatelessWidget {
  const _MoreChoice({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      label: 'More colours in the shop',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: wm.foam, shape: BoxShape.circle),
              child: Icon(Icons.add_rounded, color: wm.base, size: 30),
            ),
            const SizedBox(height: 4),
            Text('More', style: wmText(13, wm.pale)),
          ],
        ),
      ),
    );
  }
}

class _MorphChoice extends StatelessWidget {
  const _MorphChoice({required this.morph, required this.selected, required this.onTap});

  final AxoMorph morph;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      selected: selected,
      label: '${morph.label} axolotl',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: selected ? wm.light : wm.foam,
                shape: BoxShape.circle,
                border: Border.all(color: selected ? wm.base : Colors.transparent, width: 2.5),
              ),
              child: Center(child: AxoAvatar(morph: morph, height: 46)),
            ),
            const SizedBox(height: 4),
            Text(morph.label, style: wmText(13, selected ? wm.deep : wm.pale)),
          ],
        ),
      ),
    );
  }
}
