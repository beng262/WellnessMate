import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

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
