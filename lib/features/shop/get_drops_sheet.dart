import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_config.dart';
import '../../core/theme/comfort_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import '../auth/auth_repository.dart';
import '../goals/goal.dart';
import 'catalog.dart';
import 'drops.dart';

/// More drops when there aren't enough: a short video a few times a day, or
/// a pack from the app store. [need] is how many more the thing being
/// looked at costs.
Future<void> showGetDropsSheet(BuildContext context, {int? need}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => _GetDropsSheet(need: need),
  );
}

final _count = NumberFormat.decimalPattern();

class _GetDropsSheet extends ConsumerStatefulWidget {
  const _GetDropsSheet({this.need});

  final int? need;

  @override
  ConsumerState<_GetDropsSheet> createState() => _GetDropsSheetState();
}

class _GetDropsSheetState extends ConsumerState<_GetDropsSheet> {
  /// Null while the store is asked.
  List<DropPack>? _packs;
  bool _watching = false;

  StreamSubscription<PackNews>? _news;

  @override
  void initState() {
    super.initState();
    final store = ref.read(dropStoreProvider);
    store.packs().catchError((Object _) => const <DropPack>[]).then((packs) {
      if (mounted) setState(() => _packs = packs);
    });
    // A pack coming through while the sheet is up gets a thank-you.
    _news = store.news.listen((pack) {
      if (!mounted) return;
      if (pack.saved) Buzz.medium();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pack.saved
                ? '+${_count.format(pack.drops)} drops. Thank you!'
                : "Your purchase went through, but the drops couldn't be saved yet. "
                      "They'll be added the next time you open the app.",
          ),
        ),
      );
    });
  }

  @override
  void dispose() {
    _news?.cancel();
    super.dispose();
  }

  Future<void> _watch(int day, int watched) async {
    final uid = ref.read(currentUidProvider);
    if (uid == null || watched >= adsPerDay || _watching) return;
    final repo = ref.read(dropsRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _watching = true);
    final result = await ref.read(rewardedVideosProvider).show();
    var saved = true;
    if (result == VideoResult.watched) {
      // Filed under the day it is now: midnight may have passed during the
      // video, and the rules only take today's.
      final now = utcDayNumber(DateTime.now());
      try {
        // Offline, the write waits for a connection; no need to wait with it.
        await repo
            .grantVideo(uid, now, (now == day ? watched : 0) + 1)
            .timeout(const Duration(seconds: 5), onTimeout: () {});
        Buzz.medium();
      } catch (e, s) {
        saved = false;
        reportError(null, e, s);
      }
    }
    if (mounted) setState(() => _watching = false);
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (result) {
          VideoResult.watched when !saved => "That didn't save, sorry. Check your connection and try again.",
          VideoResult.watched => '+$adDrops drops. Thank you!',
          VideoResult.skipped => 'The drops come when the video plays to the end.',
          VideoResult.unavailable => 'No video right now. Try again a bit later.',
        }),
      ),
    );
  }

  Future<void> _buy(DropPack pack) async {
    Buzz.select();
    final store = ref.read(dropStoreProvider);
    final messenger = ScaffoldMessenger.of(context);
    final opened = await store.buy(pack).catchError((Object _) => false);
    if (!opened) {
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't open the store. Try again.")));
    } else if (store.isTest) {
      Buzz.medium();
      messenger.showSnackBar(SnackBar(content: Text('+${_count.format(pack.drops)} drops. (A test purchase, free.)')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final drops = ref.watch(dropsProvider);
    final day = utcDayNumber(DateTime.now());
    final watched = adsWatched(ref.watch(dropGrantsProvider).value ?? const [], day);
    final left = adsPerDay - watched;
    final need = widget.need;
    final dropBlue = wm.tint(const Color(0xFF2595FF));
    final dropInk = wm.tint(const Color(0xFF0054A3));

    return SafeArea(
      // Scrolls when it's taller than the screen: a small phone, or big text.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 5,
                decoration: BoxDecoration(color: wm.mist, borderRadius: BorderRadius.circular(3)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('Get more drops', style: wmText(22, wm.deep, bold: true)),
                  ),
                ),
                Container(
                  height: 32,
                  padding: const EdgeInsets.only(left: 12, right: 9),
                  decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(16)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(drops == null ? '...' : _count.format(drops), style: wmText(15, dropInk, bold: true)),
                      const SizedBox(width: 4),
                      VectorIcon(WmIcon.drop, size: 16, color: dropBlue),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              need != null && need > 0
                  ? 'You need ${_count.format(need)} more for this.'
                  : 'Drops come from finishing goals, and here when you want a few more.',
              style: wmText(15, wm.text),
            ),
            const SizedBox(height: 16),
            // A short video, a few times a day.
            if (AppConfig.videosOn) ...[
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(18)),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(Icons.play_arrow_rounded, size: 28, color: wm.deep),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Watch a short video', style: wmText(16, wm.ink, bold: true)),
                          Text(
                            left > 0
                                ? '+$adDrops drops · $left of $adsPerDay left today'
                                : 'All $adsPerDay watched today',
                            style: wmText(13, wm.pale),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 40,
                      child: FilledButton(
                        onPressed: left > 0 && !_watching ? () => _watch(day, watched) : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: wm.deep,
                          disabledBackgroundColor: wm.mist,
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          textStyle: wmText(15, Colors.white, bold: true),
                        ),
                        child: _watching
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                              )
                            : Text(left > 0 ? 'Watch' : 'Tomorrow'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
            ],
            Text('Drop packs', style: wmTitle(17, wm.deep)),
            const SizedBox(height: 10),
            SizedBox(
              height: 150,
              child: Row(
                children: [
                  for (final (i, MapEntry(key: id, value: amount)) in dropPacks.entries.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _PackCard(
                        id: id,
                        drops: amount,
                        size: i + 1,
                        // The store's price, once it's answered; none if it
                        // can't sell packs right now.
                        price: _packs == null ? '...' : _packs!.where((p) => p.id == id).firstOrNull?.price,
                        onBuy: switch (_packs?.where((p) => p.id == id).firstOrNull) {
                          final pack? => () => _buy(pack),
                          null => null,
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (_packs != null && _packs!.isEmpty) ...[
              const SizedBox(height: 8),
              Text(
                "The store isn't answering right now. Try again in a little while.",
                textAlign: TextAlign.center,
                style: wmText(13, wm.pale),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              'Your first $paidGoalsADay goals each day earn drops: $dropsPerGoal each, up to $maxGoalDrops for big ones. The rest earn love.',
              textAlign: TextAlign.center,
              style: wmText(13, wm.pale),
            ),
          ],
        ),
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  const _PackCard({required this.id, required this.drops, required this.size, required this.price, this.onBuy});

  final String id;
  final int drops;

  /// 1 to 3: how big a pack it is, for the picture.
  final int size;

  /// Null when it can't be bought right now.
  final String? price;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final dropBlue = wm.tint(const Color(0xFF2595FF));
    final name = dropPackNames[id] ?? '';
    return Semantics(
      button: onBuy != null,
      enabled: onBuy != null,
      label: '$name, ${_count.format(drops)} drops${price == null ? ', not available right now' : ' for $price'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onBuy,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: size == 3 ? dropBlue.withValues(alpha: 0.5) : wm.light, width: 2),
          ),
          child: Column(
            children: [
              // One, two or three drops, bigger for bigger packs.
              SizedBox(
                height: 34,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var k = 0; k < size; k++)
                      Padding(
                        padding: EdgeInsets.only(bottom: k.isOdd ? 6 : 0),
                        child: VectorIcon(WmIcon.drop, size: k == 0 ? 28 : 20, color: dropBlue),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(_count.format(drops), style: wmText(18, wm.ink, bold: true)),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(name, style: wmText(12, wm.pale)),
              ),
              const Spacer(),
              Container(
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: onBuy == null ? wm.mist : wm.deep,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(price ?? 'Not now', style: wmText(14, Colors.white, bold: true)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
