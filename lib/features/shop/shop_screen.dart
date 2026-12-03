import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';
import '../room/room_scene.dart';
import '../room/room_view.dart';
import 'catalog.dart';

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
  ShopItem? _trying;
  final _axo = GlobalKey<LivingAxoState>();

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
      item?.accessory == null ? p.outfit : p.outfit.wearing(item!.accessory!),
      item?.furniture == null ? p.room : p.room.placing(item!.furniture!),
    );
  }

  bool _inUse(UserProfile p, ShopItem item) =>
      (item.morph != null && p.morph == item.morph) ||
      (item.accessory != null && p.outfit.wears(item.accessory!)) ||
      (item.furniture != null && p.room.has(item.furniture!));

  void _act(UserProfile profile, ShopItem item, int drops) {
    final uid = ref.read(currentUidProvider);
    if (uid == null) return;
    final repo = ref.read(profileRepositoryProvider);
    void failed(Object e, StackTrace stack) =>
        reportError(mounted ? context : null, e, stack, message: "Couldn't save that. Try again.");

    if (!owns(profile, item)) {
      if (drops < item.price) return;
      HapticFeedback.mediumImpact();
      repo.buy(uid, item, profile).catchError(failed);
      _axo.currentState?.celebrate();
      showMessage(context, 'You got the ${item.name}!');
    } else if (_inUse(profile, item)) {
      // Take it off, or out of the room. A colour can't be "taken off".
      if (item.accessory != null) {
        repo.setOutfit(uid, profile.outfit.without(item.accessory!.slot)).catchError(failed);
      } else if (item.furniture != null) {
        repo.setRoom(uid, profile.room.clearing(item.furniture!.slot)).catchError(failed);
      }
    } else {
      HapticFeedback.selectionClick();
      repo.use(uid, item, profile).catchError(failed);
      _axo.currentState?.boop();
    }
    setState(() => _trying = null);
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final drops = ref.watch(dropsProvider);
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
        child: SafeArea(
          bottom: false,
          child: profile == null
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : Column(
                  children: [
                    _Header(drops: drops),
                    _Stage(
                      profile: profile,
                      preview: _preview(profile),
                      room: _tab == ShopTab.room,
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
                            owned: owns(profile, item),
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
      ),
      bottomSheet: profile == null || _trying == null
          ? null
          : _ActionBar(
              item: _trying!,
              owned: owns(profile, _trying!),
              inUse: _inUse(profile, _trying!),
              drops: drops ?? 0,
              onPressed: () => _act(profile, _trying!, drops ?? 0),
            ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.drops});

  final int? drops;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 16, 4),
      child: Row(
        children: [
          BackArrowButton(onPressed: () => context.pop()),
          const SizedBox(width: 4),
          Semantics(header: true, child: Text('Shop', style: wmText(26, Colors.white, bold: true))),
          const Spacer(),
          Container(
            height: 34,
            padding: const EdgeInsets.only(left: 14, right: 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
            child: Row(
              children: [
                Text(drops == null ? '...' : '$drops', style: wmText(16, wm.tint(const Color(0xFF0054A3)))),
                const SizedBox(width: 5),
                VectorIcon(WmIcon.drop, size: 18, color: wm.tint(const Color(0xFF2595FF))),
              ],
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
  ShopTab.hats: Icons.auto_awesome_rounded,
  ShopTab.glasses: Icons.visibility_rounded,
  ShopTab.neckwear: Icons.checkroom_rounded,
  ShopTab.room: Icons.chair_rounded,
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
        ? (item.furniture != null ? 'In your room' : (item.morph != null ? 'Your colour' : 'Wearing'))
        : (owned ? 'Owned' : null);
    return Semantics(
      button: true,
      selected: selected,
      label: '${item.name}, ${status ?? '${item.price} drops'}. Try it',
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
                        child: _ItemPicture(item: item, profile: profile),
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
              Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: wmText(14, wm.ink),
              ),
              const SizedBox(height: 2),
              if (status != null)
                Text(status, style: wmText(12, inUse ? wm.deep : wm.pale, bold: inUse))
              else
                Container(
                  padding: const EdgeInsets.fromLTRB(8, 1, 6, 1),
                  decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(9)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('${item.price}', style: wmText(13, wm.tint(const Color(0xFF0054A3)), bold: true)),
                      const SizedBox(width: 3),
                      VectorIcon(WmIcon.drop, size: 12, color: wm.tint(const Color(0xFF2595FF))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ItemPicture extends StatelessWidget {
  const _ItemPicture({required this.item, required this.profile});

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
        if (item.morph != null) return AxoAvatar(morph: item.morph!, height: box);
        // Accessories: a close-up of your axolotl wearing it.
        final a = item.accessory!;
        final outfit = AxoOutfit.none.wearing(a);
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

/// Buy, wear, place or take off whatever is being tried.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.item,
    required this.owned,
    required this.inUse,
    required this.drops,
    required this.onPressed,
  });

  final ShopItem item;
  final bool owned;
  final bool inUse;
  final int drops;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final short = !owned && drops < item.price;
    final String label;
    if (!owned) {
      label = short ? 'Need ${item.price - drops} more drops' : 'Buy for ${item.price}';
    } else if (inUse) {
      label = item.morph != null ? 'Your colour' : (item.furniture != null ? 'Take it out' : 'Take it off');
    } else {
      label = item.morph != null ? 'Use this colour' : (item.furniture != null ? 'Place it' : 'Wear it');
    }
    final enabled = !short && !(inUse && item.morph != null);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.15), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: wmText(20, wm.ink, bold: true)),
                if (short) Text('$dropsPerGoal drops for every goal', style: wmText(13, wm.pale)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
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
                      if (!owned && !short) ...[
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
    );
  }
}
