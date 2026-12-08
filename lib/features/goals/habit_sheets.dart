import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../core/axo/axo_stage.dart';
import '../../core/axo/living_axo.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/wm.dart';
import '../profile/user_profile.dart';
import '../shop/catalog.dart';
import '../shop/shop_screen.dart';
import 'goal.dart';
import 'habits.dart';

/// A gift for showing up: the newest one large, with how many came with it.
Future<void> showGiftSheet(
  BuildContext context,
  List<ShopItem> gifts, {
  required int shownUp,
  required UserProfile profile,
}) {
  final gift = gifts.last;
  final more = gifts.length - 1;
  return _sheet(
    context,
    // On a soft circle, so pale gifts like the white cushion still show.
    picture: Container(
      width: 136,
      height: 136,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: context.wm.foam, shape: BoxShape.circle),
      child: ShopItemPicture(item: gift, profile: profile),
    ),
    title: 'A gift for showing up',
    body:
        'You\'ve shown up on $shownUp days. That\'s $shownUp days of looking after yourself, '
        'and the ${gift.name} is yours to keep.'
        '${more > 0 ? ' ${more == 1 ? 'One more gift is' : '$more more gifts are'} waiting in the market too.' : ''}',
    primary: 'See it in the market',
    secondary: 'Thanks!',
    onPrimary: (sheet) {
      Navigator.of(sheet).pop();
      context.push(Routes.marketTab(gift.tab));
    },
  );
}

/// The axolotl has grown into [stage]: a picture of it at its new size.
/// Any [gifts] that came the same day are mentioned here, so there's one
/// sheet, not two.
Future<void> showGrowthSheet(
  BuildContext context,
  AxoStage stage, {
  required int shownUp,
  required UserProfile profile,
  List<ShopItem> gifts = const [],
}) {
  final pet = profile.petName;
  final gift = switch (gifts.length) {
    0 => '',
    1 => ' A gift came too: the ${gifts.single.name} is yours, waiting in the market.',
    final n => ' $n gifts came too, waiting in the market.',
  };
  return _sheet(
    context,
    picture: Container(
      width: 136,
      height: 136,
      alignment: Alignment.bottomCenter,
      padding: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(color: context.wm.foam, shape: BoxShape.circle),
      child: AxoAvatar(morph: profile.morph, outfit: profile.outfit, height: 104, growth: stage.growth),
    ),
    title: '$pet grew!',
    body:
        '$pet is ${stage.aLabel} now. ${stage.about} You\'ve shown up on $shownUp days, '
        'and $pet grew a little on every one.$gift',
    primary: 'See how $pet grows',
    secondary: 'Lovely!',
    onPrimary: (sheet) {
      Navigator.of(sheet).pop();
      showGrowingUpSheet(context, shownUp: shownUp, profile: profile);
    },
  );
}

/// Every stage of growing up: the ones reached in colour, the rest faint,
/// with the days of showing up each one takes.
Future<void> showGrowingUpSheet(BuildContext context, {required int shownUp, required UserProfile profile}) {
  final wm = context.wm;
  final pet = profile.petName;
  final now = AxoStage.of(shownUp);
  final next = now.next;
  final left = next == null ? 0 : next.from - shownUp;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          children: [
            Semantics(header: true, child: Text('Growing up', style: wmText(20, wm.deep, bold: true))),
            const SizedBox(height: 6),
            Text(
              '$pet grows a little every day you show up, and you\'ve shown up on $shownUp. '
              'Days are never lost, so $pet never shrinks, and there\'s no rush. '
              '${next == null ? '$pet is all grown up now.' : '${next.label} comes in $left more ${left == 1 ? 'day' : 'days'}.'}',
              style: wmText(14, wm.text),
            ),
            const SizedBox(height: 10),
            for (final s in AxoStage.values)
              MergeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        alignment: Alignment.bottomCenter,
                        padding: const EdgeInsets.only(bottom: 5),
                        decoration: BoxDecoration(
                          color: s == now ? wm.foam : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Opacity(
                          opacity: s.index <= now.index ? 1 : 0.3,
                          child: AxoAvatar(morph: profile.morph, outfit: profile.outfit, height: 50, growth: s.growth),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${s.level}. ${s.label}',
                              style: wmText(15, s.index <= now.index ? wm.ink : wm.mist, bold: true),
                            ),
                            Text(s.about, style: wmText(13, s.index <= now.index ? wm.text : wm.pale)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (s == now)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(color: wm.deep, borderRadius: BorderRadius.circular(12)),
                          child: Text('Now', style: wmText(13, Colors.white, bold: true)),
                        )
                      else if (s.index < now.index)
                        Semantics(
                          label: 'Reached',
                          child: const Icon(Icons.check_circle_rounded, color: Color(0xFF2FBF98)),
                        )
                      else
                        Text('${s.from} days', style: wmText(14, wm.pale)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Offers to move a goal that's become a habit off the daily list. True if
/// it should graduate.
Future<bool?> showGraduateSheet(BuildContext context, Goal goal, int daysDone, {required String petName}) {
  final wm = context.wm;
  return _sheet<bool>(
    context,
    picture: Container(
      width: 88,
      height: 88,
      decoration: BoxDecoration(color: wm.foam, shape: BoxShape.circle),
      child: Icon(Icons.school_rounded, size: 46, color: wm.deep),
    ),
    title: '"${goal.title}" is a habit now',
    body:
        'You did it on $daysDone of the last $habitWindow days. You don\'t need $petName to remind you any '
        'more: it\'s yours. Graduate it and it leaves your daily list, kept with your habits on your profile.',
    primary: 'Graduate it',
    secondary: 'Keep it on my list',
    onPrimary: (sheet) => Navigator.of(sheet).pop(true),
  );
}

Future<T?> _sheet<T>(
  BuildContext context, {
  required Widget picture,
  required String title,
  required String body,
  required String primary,
  required String secondary,
  required void Function(BuildContext sheet) onPrimary,
}) {
  final wm = context.wm;
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: picture),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(title, textAlign: TextAlign.center, style: wmText(20, wm.deep, bold: true)),
            ),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: wmText(15, wm.text)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () => onPrimary(sheet),
                style: FilledButton.styleFrom(
                  backgroundColor: wm.deep,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  textStyle: wmText(17, Colors.white, bold: true),
                ),
                child: Text(primary),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.of(sheet).pop(),
              child: Text(secondary, style: wmText(15, wm.base, bold: true)),
            ),
          ],
        ),
      ),
    ),
  );
}
