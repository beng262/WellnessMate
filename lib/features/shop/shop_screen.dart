import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/axo_painter.dart';
import '../../core/axo/living_axo.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import '../auth/auth_repository.dart';
import '../goals/goal_repository.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';
import '../room/room_scene.dart';
import '../room/room_view.dart';
import 'catalog.dart';
import 'get_drops_sheet.dart';
import '../../core/theme/comfort_settings.dart';

/// The shop: new colours, things to wear and furniture, bought with drops.
/// Tap anything to try it on first.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key, this.initialTab = ShopTab.colours});

  final ShopTab initialTab;

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  late ShopTab _tab = widget.initialTab;

  /// Days shown up, for gifts.
  int _shownUp = 0;
  ShopItem? _trying;
  AxoPart _part = AxoPart.gills;
  final _axo = GlobalKey<LivingAxoState>();

  /// Notes float above the bar along the bottom, not over its button.
  static const _aboveBar = 104.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(shopVisitedProvider.notifier).markVisited();
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });
  }

  /// What's shown: the axolotl and room as they are, with [_trying] on.
  (AxoMorph, AxoOutfit, RoomSetup) _preview(UserProfile p) {
    final item = _trying;
    return (
      item?.morph ?? p.morph,
      switch (item) {
        ShopItem(:final accessory?) => p.outfit.wearing(accessory),
        ShopItem(:final paint?) => p.outfit.painting(_part, paint),
        _ => p.outfit,
      },
      switch (item) {
        ShopItem(:final furniture?) when p.room.count(furniture) < RoomSetup.maxCopies => p.room.placing(furniture),
        ShopItem(:final style?) => p.room.styled(style),
        _ => p.room,
      },
    );
  }

  bool _inUse(UserProfile p, ShopItem item) =>
      (item.morph != null && p.morph == item.morph) ||
      (item.accessory != null && p.outfit.wears(item.accessory!)) ||
      (item.furniture != null && p.room.has(item.furniture!)) ||
      (item.style != null && p.room.hasStyle(item.style!));

  void _act(UserProfile profile, ShopItem item, int drops) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final repo = ref.read(profileRepositoryProvider);
    void failed(Object e, StackTrace stack) =>
        reportError(mounted ? context : null, e, stack, message: "Couldn't save that. Try again.");
    final f = item.furniture;

    if (!owns(profile, item, shownUp: _shownUp)) {
      // Gifts only come from showing up.
      if (item.gift) return;
      if (drops < item.price) {
        showGetDropsSheet(context, need: item.price - drops);
        return;
      }
      Buzz.medium();
      repo
          .buy(uid, item, profile, outfit: item.paint == null ? null : profile.outfit.painting(_part, item.paint))
          .catchError(failed);
      _axo.currentState?.celebrate();
      showMessage(context, 'You got the ${item.name}!', above: _aboveBar);
    } else if (f != null) {
      // Place another copy already owned, or buy one more, up to three.
      final copies = copiesOwned(profile, f, shownUp: _shownUp);
      if (profile.room.count(f) < copies) {
        Buzz.select();
        repo.setRoom(uid, profile.room.placing(f)).catchError(failed);
        _axo.currentState?.boop();
      } else if (copies < RoomSetup.maxCopies) {
        if (drops < item.price) {
          showGetDropsSheet(context, need: item.price - drops);
          return;
        }
        Buzz.medium();
        repo.buy(uid, item, profile, id: nextCopyId(profile, f, shownUp: _shownUp)).catchError(failed);
        _axo.currentState?.celebrate();
        showMessage(context, 'Another ${item.name}!', above: _aboveBar);
      }
    } else if (_inUse(profile, item)) {
      // Take it off. A colour or a wall, door or floor can't be "taken off".
      if (item.accessory != null) {
        repo.setOutfit(uid, profile.outfit.without(item.accessory!.slot)).catchError(failed);
      }
    } else {
      Buzz.select();
      repo.use(uid, item, profile).catchError(failed);
      _axo.currentState?.boop();
    }
    setState(() => _trying = null);
  }

  /// Takes the newest [f] out of the room; it stays owned.
  void _takeOut(UserProfile profile, Furniture f) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    Buzz.select();
    ref
        .read(profileRepositoryProvider)
        .setRoom(uid, profile.room.removing(f))
        .catchError(
          (Object e, StackTrace stack) =>
              reportError(mounted ? context : null, e, stack, message: "Couldn't save that. Try again."),
        );
  }

  /// Painting with a paint already owned saves straight away.
  void _repaint(AxoOutfit outfit) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    Buzz.select();
    ref
        .read(profileRepositoryProvider)
        .setOutfit(uid, outfit)
        .catchError(
          (Object e, StackTrace stack) =>
              reportError(mounted ? context : null, e, stack, message: "Couldn't save that. Try again."),
        );
    _axo.currentState?.boop();
    setState(() => _trying = null);
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final drops = ref.watch(dropsProvider);
    _shownUp = ref.watch(petStatsProvider).value?.activeDays ?? 0;
    final items = shopItems.where((i) => i.tab == _tab).toList();
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [wm.track, wm.sky],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Stack(
          children: [
            SafeArea(
              bottom: false,
              child: profile == null
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : Column(
                      children: [
                        _Header(drops: drops, onGetDrops: () => showGetDropsSheet(context)),
                        _Stage(
                          profile: profile,
                          preview: _preview(profile),
                          room: _tab.showsRoom,
                          axoKey: _axo,
                        ),
                        const SizedBox(height: 12),
                        _Tabs(
                          selected: _tab,
                          onSelect: (tab) => setState(() {
                            _tab = tab;
                            _trying = null;
                          }),
                        ),
                        const SizedBox(height: 10),
                        if (_tab == ShopTab.paint)
                          Expanded(
                            child: _PaintPicker(
                              profile: profile,
                              part: _part,
                              trying: _trying?.paint,
                              onPart: (part) => setState(() => _part = part),
                              onPaint: _repaint,
                              onTry: (paint) => setState(
                                () => _trying = _trying?.paint == paint ? null : itemForPaint(paint),
                              ),
                            ),
                          )
                        else
                          Expanded(
                            child: GridView.builder(
                              padding: EdgeInsets.fromLTRB(16, 4, 16, 100 + bottomInset),
                              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 130,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                childAspectRatio: 0.78,
                              ),
                              itemCount: items.length,
                              itemBuilder: (context, i) {
                                final item = items[i];
                                return _ItemCard(
                                  item: item,
                                  profile: profile,
                                  owned: owns(profile, item, shownUp: _shownUp),
                                  inUse: _inUse(profile, item),
                                  selected: _trying?.id == item.id,
                                  onTap: () => setState(() => _trying = _trying?.id == item.id ? null : item),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
            ),
            // What's being tried floats above the bottom, like the home
            // screen's bar, clear of the rounded corners.
            Positioned(
              left: 16,
              right: 16,
              bottom: 12 + bottomInset,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(animation),
                    child: child,
                  ),
                ),
                child: switch ((profile, _trying)) {
                  (final profile?, final item?) => _ActionBar(
                    key: ValueKey(item.id),
                    item: item,
                    owned: owns(profile, item, shownUp: _shownUp),
                    inUse: _inUse(profile, item),
                    drops: drops,
                    placed: item.furniture == null ? 0 : profile.room.count(item.furniture!),
                    copies: item.furniture == null ? 0 : copiesOwned(profile, item.furniture!, shownUp: _shownUp),
                    // Only what's on show can be acted on: not a bar on its
                    // way out, and not before the balance is known.
                    onPressed: () {
                      if (drops != null && identical(_trying, item)) _act(profile, item, drops);
                    },
                    onTakeOut: item.furniture == null ? null : () => _takeOut(profile, item.furniture!),
                    shownUp: _shownUp,
                  ),
                  _ => const SizedBox.shrink(),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.drops, required this.onGetDrops});

  final int? drops;
  final VoidCallback onGetDrops;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 16, 4),
      child: Row(
        children: [
          BackArrowButton(onPressed: () => context.pop()),
          const SizedBox(width: 4),
          Semantics(header: true, child: Text('Market', style: wmText(26, Colors.white, bold: true))),
          const Spacer(),
          Semantics(
            button: true,
            label: '${drops == null ? '' : '${dropsText(drops!)} drops. '}Get more drops',
            onTap: onGetDrops,
            excludeSemantics: true,
            child: GestureDetector(
              onTap: onGetDrops,
              child: Container(
                height: 34,
                padding: const EdgeInsets.only(left: 14, right: 4),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
                child: Row(
                  children: [
                    Text(
                      drops == null ? '...' : dropsText(drops!),
                      style: wmText(16, wm.tint(const Color(0xFF0054A3))),
                    ),
                    const SizedBox(width: 5),
                    VectorIcon(WmIcon.drop, size: 18, color: wm.tint(const Color(0xFF2595FF))),
                    const SizedBox(width: 6),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(color: wm.deep, shape: BoxShape.circle),
                      child: const Icon(Icons.add_rounded, size: 18, color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The preview: your axolotl trying things on, or the whole room.
class _Stage extends StatelessWidget {
  const _Stage({required this.profile, required this.preview, required this.room, required this.axoKey});

  final UserProfile profile;
  final (AxoMorph, AxoOutfit, RoomSetup) preview;
  final bool room;
  final GlobalKey<LivingAxoState> axoKey;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final (morph, outfit, setup) = preview;
    final height = math.min(250.0, MediaQuery.sizeOf(context).height * 0.3);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: room
              ? RoomScene(setup: setup, morph: morph, outfit: outfit, axoKey: axoKey)
              : DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.2),
                      radius: 0.9,
                      colors: [Colors.white.withValues(alpha: 0.85), wm.light.withValues(alpha: 0.6)],
                    ),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(child: CustomPaint(painter: _StageBackdrop(wm))),
                      Positioned(
                        bottom: height * 0.06,
                        child: Container(
                          width: height * 0.62,
                          height: height * 0.1,
                          decoration: BoxDecoration(
                            color: wm.pale.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.all(Radius.elliptical(height * 0.31, height * 0.05)),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: height * 0.08,
                        child: LivingAxo(
                          key: axoKey,
                          morph: morph,
                          outfit: outfit,
                          height: height * 0.8,
                          semanticLabel: '${profile.petName} trying things on',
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

/// Soft stripes and a few sparkles behind the dressing-up stage.
class _StageBackdrop extends CustomPainter {
  _StageBackdrop(this.wm);

  final WmPalette wm;

  @override
  void paint(Canvas canvas, Size size) {
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.22);
    for (var x = 0.0; x < size.width; x += 30) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 13, size.height), stripe);
    }
    for (final (dx, dy, r, color) in const [
      (0.14, 0.2, 7.0, Color(0xFFFFD45C)),
      (0.85, 0.16, 9.0, Color(0xFFFF9EC4)),
      (0.9, 0.55, 6.0, Color(0xFFB4A8FA)),
      (0.1, 0.62, 8.0, Color(0xFF8ED7B7)),
      (0.24, 0.42, 4.5, Color(0xFFFF9EC4)),
      (0.74, 0.36, 4.5, Color(0xFFFFD45C)),
    ]) {
      sparkle(canvas, Offset(size.width * dx, size.height * dy), r, color.withValues(alpha: 0.9));
    }
  }

  @override
  bool shouldRepaint(_StageBackdrop old) => old.wm != wm;
}

const _tabIcons = {
  ShopTab.colours: Icons.palette_rounded,
  ShopTab.paint: Icons.brush_rounded,
  ShopTab.markings: Icons.bubble_chart_rounded,
  ShopTab.hats: Icons.auto_awesome_rounded,
  ShopTab.glasses: Icons.visibility_rounded,
  ShopTab.neckwear: Icons.checkroom_rounded,
  ShopTab.room: Icons.chair_rounded,
  ShopTab.wallDecor: Icons.filter_frames_rounded,
  ShopTab.wallpaper: Icons.wallpaper_rounded,
  ShopTab.windows: Icons.window_rounded,
  ShopTab.doors: Icons.door_front_door_rounded,
  ShopTab.floors: Icons.texture_rounded,
};

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});

  final ShopTab selected;
  final ValueChanged<ShopTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final tab in ShopTab.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Semantics(
                button: true,
                selected: tab == selected,
                label: tab.label,
                onTap: () => onSelect(tab),
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => onSelect(tab),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tab == selected ? wm.deep : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(_tabIcons[tab], size: 17, color: tab == selected ? Colors.white : wm.text),
                        const SizedBox(width: 5),
                        Text(tab.label, style: wmText(15, tab == selected ? Colors.white : wm.text)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.profile,
    required this.owned,
    required this.inUse,
    required this.selected,
    required this.onTap,
  });

  final ShopItem item;
  final UserProfile profile;
  final bool owned;
  final bool inUse;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final status = inUse
        ? (item.forRoom ? 'In your room' : (item.morph != null ? 'Your colour' : 'Wearing'))
        : (owned ? 'Owned' : null);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${item.name}, ${status ?? (item.gift ? 'a gift after ${item.giftAt} days of showing up' : '${dropsText(item.price)} drops')}. Try it',
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? wm.deep : Colors.transparent, width: 2.5),
            boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.07), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
          child: Column(
            children: [
              Expanded(
                child: Stack(
                  children: [
                    // A soft spotlight behind each item.
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: RadialGradient(
                            colors: [wm.foam, wm.light.withValues(alpha: 0.55)],
                            radius: 0.8,
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: Center(
                        child: ShopItemPicture(item: item, profile: profile),
                      ),
                    ),
                    if (owned)
                      Positioned(
                        top: 4,
                        right: 4,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: inUse ? wm.deep : const Color(0xFF2FBF98),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Icon(inUse ? Icons.star_rounded : Icons.check_rounded, size: 11, color: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              // Shrinks a long name to fit rather than cutting it off.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.name, maxLines: 1, style: wmText(14, wm.ink)),
              ),
              const SizedBox(height: 2),
              if (status != null)
                Text(status, style: wmText(12, inUse ? wm.deep : wm.pale, bold: inUse))
              else
                // Shrinks to fit a narrow card rather than spilling over.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(8, 1, 6, 1),
                    decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(9)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // A gift says the day it comes; everything else
                        // its price.
                        if (item.gift) ...[
                          Icon(Icons.card_giftcard_rounded, size: 12, color: wm.tint(const Color(0xFF0054A3))),
                          const SizedBox(width: 3),
                          Text(
                            'Day ${item.giftAt}',
                            style: wmText(13, wm.tint(const Color(0xFF0054A3)), bold: true),
                          ),
                        ] else ...[
                          Text(
                            dropsText(item.price),
                            style: wmText(13, wm.tint(const Color(0xFF0054A3)), bold: true),
                          ),
                          const SizedBox(width: 3),
                          VectorIcon(WmIcon.drop, size: 12, color: wm.tint(const Color(0xFF2595FF))),
                        ],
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
}

class ShopItemPicture extends StatelessWidget {
  const ShopItemPicture({super.key, required this.item, required this.profile});

  final ShopItem item;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final box = math.min(c.maxWidth, c.maxHeight);
        if (item.furniture != null) {
          return FurniturePicture(furniture: item.furniture!, size: box, morph: profile.morph);
        }
        if (item.style != null) return RoomStylePicture(style: item.style!, size: box);
        if (item.morph != null) return AxoAvatar(morph: item.morph!, height: box);
        if (item.colours != null) {
          return FurniturePicture(furniture: item.colours!, size: box, morph: profile.morph);
        }
        if (item.paint != null) {
          return Center(
            child: Container(
              width: box * 0.6,
              height: box * 0.6,
              decoration: BoxDecoration(
                color: item.paint!.color,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
            ),
          );
        }
        // Accessories: a close-up of your axolotl wearing it; markings show
        // the whole axolotl.
        final a = item.accessory!;
        final outfit = profile.outfit.paintOnly.wearing(a);
        if (a.slot == AxoSlot.skin) return AxoAvatar(morph: profile.morph, outfit: outfit, height: box);
        final full = box * (a.slot == AxoSlot.neck ? 1.25 : 1.55);
        final topCrop = a.slot == AxoSlot.neck ? 0.12 : -0.02;
        return SizedBox.square(
          dimension: box,
          child: ClipRect(
            child: OverflowBox(
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              alignment: Alignment.topCenter,
              child: Transform.translate(
                offset: Offset(0, -full * topCrop + (a.slot == AxoSlot.head ? box * 0.12 : 0)),
                child: AxoAvatar(morph: profile.morph, outfit: outfit, height: full),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Buy, wear, place or take off whatever is being tried. Furniture can be
/// placed up to as many times as it's owned, and bought up to three times.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    super.key,
    required this.item,
    required this.owned,
    required this.inUse,
    required this.drops,
    required this.onPressed,
    this.placed = 0,
    this.copies = 0,
    this.onTakeOut,
    this.shownUp = 0,
  });

  final ShopItem item;
  final bool owned;
  final bool inUse;

  /// The balance, or null while it's loading: nothing can be bought yet.
  final int? drops;
  final VoidCallback onPressed;

  /// For furniture: how many are in the room, and how many are owned.
  final int placed;
  final int copies;
  final VoidCallback? onTakeOut;

  /// Days shown up, for how far off a gift is.
  final int shownUp;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final isPiece = item.furniture != null;
    // Buying the first one, or another copy.
    final buying = !item.gift && (!owned || (isPiece && placed >= copies && copies < RoomSetup.maxCopies));
    final have = drops;
    final short = buying && have != null && have < item.price;
    final String label;
    String? hint;
    var enabled = true;
    if (item.gift && !owned) {
      // Never sold: it comes with showing up.
      final left = item.giftAt! - shownUp;
      label = 'A gift on day ${item.giftAt}';
      hint = '$left more ${left == 1 ? 'day' : 'days'} of showing up';
      enabled = false;
    } else if (short) {
      label = 'Get ${dropsText(item.price - have)} more';
      hint = '${owned ? 'Another costs' : 'Costs'} ${dropsText(item.price)} · you have ${dropsText(have)}';
    } else if (buying) {
      label = owned ? 'Buy another for ${dropsText(item.price)}' : 'Buy for ${dropsText(item.price)}';
      if (owned) hint = '$placed of ${RoomSetup.maxCopies} in your room';
      if (have == null) enabled = false;
    } else if (isPiece) {
      if (placed < copies) {
        label = placed == 0 ? 'Place it' : 'Place another';
      } else {
        label = 'All ${RoomSetup.maxCopies} placed';
        enabled = false;
      }
      if (placed > 0) hint = '$placed of $copies in your room';
    } else if (inUse) {
      label = item.morph != null ? 'Your colour' : (item.style != null ? 'In your room' : 'Take it off');
      // A colour, wallpaper, door or floor is swapped, never taken away.
      enabled = item.accessory != null;
    } else {
      label = item.morph != null ? 'Use this colour' : (item.style != null ? 'Use this' : 'Wear it');
    }
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.2), blurRadius: 18, offset: const Offset(0, 6))],
      ),
      padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
      child: LayoutBuilder(
        builder: (context, bar) => Row(
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: wmText(20, wm.ink, bold: true)),
                  if (hint != null)
                    Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, style: wmText(13, wm.pale)),
                  if (isPiece && placed > 0 && onTakeOut != null)
                    GestureDetector(
                      onTap: onTakeOut,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Take one out', style: wmText(14, wm.deep, bold: true)),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // At the right end, as wide as its words need: up to most of the
            // bar, so they stay readable and the name gives way first.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: bar.maxWidth * 0.62),
              child: SizedBox(
                height: 48,
                child: FilledButton(
                  onPressed: enabled ? onPressed : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: wm.deep,
                    disabledBackgroundColor: wm.mist,
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                    textStyle: wmText(16, Colors.white, bold: true),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(label),
                        if (buying) ...[
                          const SizedBox(width: 5),
                          const VectorIcon(WmIcon.drop, size: 16, color: Colors.white),
                        ],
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

/// Painting the axolotl's parts: pick a part, then a colour. A paint is
/// bought once and works on every part; one already owned goes on straight
/// away, and "Own colour" gives a part back its colour's own.
class _PaintPicker extends StatelessWidget {
  const _PaintPicker({
    required this.profile,
    required this.part,
    required this.trying,
    required this.onPart,
    required this.onPaint,
    required this.onTry,
  });

  final UserProfile profile;
  final AxoPart part;

  /// A paint being tried before it's bought.
  final AxoPaint? trying;
  final ValueChanged<AxoPart> onPart;
  final ValueChanged<AxoOutfit> onPaint;
  final ValueChanged<AxoPaint> onTry;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final outfit = profile.outfit;
    final current = outfit.paintOf(part);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    Widget swatch({
      required Color color,
      required String label,
      required bool selected,
      required VoidCallback onTap,
      bool own = false,
      bool locked = false,
    }) {
      return Semantics(
        button: true,
        selected: selected,
        label: locked ? '$label, ${dropsText(paintPrice)} drops. Try it' : label,
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(color: selected ? wm.deep : Colors.white, width: selected ? 3.5 : 3),
              boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.12), blurRadius: 5, offset: const Offset(0, 2))],
            ),
            child: own
                ? Icon(Icons.undo_rounded, size: 18, color: color.computeLuminance() > 0.5 ? wm.deep : Colors.white)
                : (selected
                      ? Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: color.computeLuminance() > 0.5 ? wm.deep : Colors.white,
                        )
                      // Not bought yet: a little drop says it's in the market.
                      : (locked
                            ? Align(
                                alignment: Alignment.bottomRight,
                                child: Container(
                                  width: 16,
                                  height: 16,
                                  padding: const EdgeInsets.all(2.5),
                                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                  child: VectorIcon(WmIcon.drop, size: 11, color: wm.tint(const Color(0xFF2595FF))),
                                ),
                              )
                            : null)),
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bottomInset),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in AxoPart.values)
              ChoiceChip(
                label: Text(p.label),
                selected: p == part,
                onSelected: (_) => onPart(p),
                showCheckmark: false,
                // Every part shows the colour it is now, so the chips never
                // re-wrap as paint goes on and comes off.
                avatar: Container(
                  decoration: BoxDecoration(
                    color: outfit.paintOf(p)?.color ?? ownColour(profile.morph, p),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
                labelStyle: wmText(14, p == part ? Colors.white : wm.text),
                selectedColor: wm.deep,
                backgroundColor: Colors.white,
                side: BorderSide.none,
                shape: const StadiumBorder(),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // A set height, so the card doesn't jump when Reset all comes and goes.
              SizedBox(
                height: 40,
                child: Row(
                  children: [
                    Expanded(child: Text('${part.label} colour', style: wmTitle(17, wm.deep))),
                    Text('${dropsText(paintPrice)} each', style: wmText(13, wm.pale)),
                    if (outfit.painted)
                      TextButton(
                        onPressed: () => onPaint(outfit.unpainted()),
                        child: Text('Reset all', style: wmText(13, wm.deep, bold: true)),
                      ),
                  ],
                ),
              ),
              if (part == AxoPart.markings && outfit[AxoSlot.skin] == null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Markings show once your axolotl wears spots, freckles or stars.',
                    style: wmText(13, wm.pale),
                  ),
                ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 6,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  swatch(
                    color: ownColour(profile.morph, part),
                    label: 'Own colour',
                    selected: trying == null && current == null,
                    own: true,
                    onTap: () => onPaint(outfit.painting(part, null)),
                  ),
                  for (final paint in AxoPaint.values)
                    if (ownsPaint(profile, paint))
                      swatch(
                        color: paint.color,
                        label: paint.label,
                        selected: trying == null && current == paint,
                        onTap: () => onPaint(outfit.painting(part, paint)),
                      )
                    else
                      swatch(
                        color: paint.color,
                        label: paint.label,
                        selected: trying == paint,
                        locked: true,
                        onTap: () => onTry(paint),
                      ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
