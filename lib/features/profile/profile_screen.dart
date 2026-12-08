import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/axo/living_axo.dart';
import '../../core/widgets/wm.dart';
import '../goals/goal_repository.dart';
import '../goals/habit_sheets.dart';
import '../goals/habits.dart';
import '../shop/catalog.dart';
import '../journal/journal_entry.dart';
import '../journal/journal_repository.dart';
import 'profile_repository.dart';
import 'user_profile.dart';
import '../../core/theme/comfort_settings.dart';

/// The profile: your axolotl's card, your streak, and your diary.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  /// Which diary entry is showing; 0 is the newest.
  int _entry = 0;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final profile = switch (ref.watch(profileProvider)) {
      AsyncData(value: final UserProfile p) => p,
      _ => null,
    };
    final stats = ref.watch(petStatsProvider).value;
    final entries = ref.watch(journalEntriesProvider);
    final scale = math.min(1.0, (width - 16) / 330);

    Widget scaled(double w, double h, Widget child) => SizedBox(
      width: w * scale,
      height: h * scale,
      child: FittedBox(
        child: SizedBox(width: w, height: h, child: child),
      ),
    );

    void newEntry() => context.push(Routes.newEntry);
    final bottom = 14 + MediaQuery.paddingOf(context).bottom;

    // Everything fits on one screen; the diary takes whatever height is
    // left and scrolls its own text. Only a phone too short for that
    // scrolls the page.
    final minHeight = 48 + (320.4 + 10 + 50) * scale + 12 + 58 + 32 + 8 + 230 + bottom;

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, box) {
              final page = Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 0, 16, 0),
                    child: Row(
                      children: [
                        BackArrowButton(onPressed: () => context.pop()),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: () => context.push(Routes.friends),
                          icon: const Icon(Icons.diversity_1_rounded, size: 18),
                          label: const Text('Friends'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: context.wm.deep,
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            textStyle: wmTitle(15, context.wm.deep),
                          ),
                        ),
                      ],
                    ),
                  ),
                  scaled(328.4, 320.4, _PetCard(profile: profile, stats: stats, now: ref.watch(clockProvider)())),
                  const SizedBox(height: 10),
                  if (!ref.watch(comfortProvider).hideStreaks) ...[
                    scaled(290, 50, _StreakBar(streak: stats?.streak ?? 0)),
                    const SizedBox(height: 12),
                  ] else
                    const SizedBox(height: 6),
                  _HabitsStrip(
                    shownUp: stats?.activeDays ?? 0,
                    habits: ref.watch(graduatedProvider).length,
                    width: 290 * scale,
                  ),
                  const SizedBox(height: 12),
                  Semantics(header: true, child: Text('Diary', style: wmText(24, Colors.white, bold: true))),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: switch (entries) {
                        AsyncData(:final value) => _DiaryCard(
                          entries: value,
                          index: value.isEmpty ? 0 : _entry.clamp(0, value.length - 1),
                          onOlder: () => setState(() => _entry++),
                          onNewer: () => setState(() => _entry--),
                          onNew: newEntry,
                        ),
                        AsyncError() => _DiaryCard(entries: const [], index: 0, failed: true, onNew: newEntry),
                        _ => _DiaryCard(entries: const [], index: 0, loading: true, onNew: newEntry),
                      },
                    ),
                  ),
                  SizedBox(height: bottom),
                ],
              );
              if (box.maxHeight >= minHeight) return page;
              return SingleChildScrollView(
                child: SizedBox(height: minHeight, child: page),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Habits made your own and gifts for showing up; opens the full list.
class _HabitsStrip extends StatelessWidget {
  const _HabitsStrip({required this.shownUp, required this.habits, required this.width});

  final int shownUp;
  final int habits;

  /// As wide as the streak bar above it.
  final double width;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final next = nextGift(shownUp);
    final left = habits == 0 ? 'Your habits' : (habits == 1 ? '1 habit' : '$habits habits');
    final right = next == null
        ? 'All gifts found'
        : 'Gift in ${next.$2 - shownUp} ${next.$2 - shownUp == 1 ? 'day' : 'days'}';
    return SizedBox(
      width: width,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          borderRadius: BorderRadius.circular(23),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.white,
            shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            builder: (_) => const _HabitsSheet(),
          ),
          child: SizedBox(
            height: 46,
            child: Row(
              children: [
                const SizedBox(width: 14),
                Icon(Icons.school_rounded, size: 20, color: wm.deep),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    left,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: wmText(15, wm.deep, bold: true),
                  ),
                ),
                Icon(Icons.card_giftcard_rounded, size: 18, color: wm.base),
                const SizedBox(width: 6),
                Text(right, maxLines: 1, style: wmText(14, wm.base, bold: true)),
                const SizedBox(width: 4),
                Icon(Icons.chevron_right_rounded, size: 22, color: wm.base),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Graduated habits, each can come back to the list, and the gifts for
/// showing up, earned and to come.
class _HabitsSheet extends ConsumerWidget {
  const _HabitsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final habits = ref.watch(graduatedProvider);
    final shownUp = ref.watch(petStatsProvider).value?.activeDays ?? 0;
    final repo = ref.read(goalRepositoryProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
          children: [
            Semantics(header: true, child: Text('Your habits', style: wmText(20, wm.deep, bold: true))),
            const SizedBox(height: 6),
            Text(
              'A daily goal done on $graduateAfter of $habitWindow days can graduate. It leaves your list '
              'because you don\'t need reminding any more.',
              style: wmText(14, wm.text),
            ),
            const SizedBox(height: 8),
            if (habits.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('None yet. Your first one is on its way.', style: wmText(14, wm.pale)),
              ),
            for (final g in habits)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.school_rounded, color: wm.deep),
                title: Text(g.title, style: wmText(15, wm.ink, bold: true)),
                trailing: TextButton(
                  onPressed: () => repo.graduate(g, back: true),
                  child: Text('Bring back', style: wmText(14, wm.base, bold: true)),
                ),
              ),
            const SizedBox(height: 16),
            Semantics(header: true, child: Text('Gifts for showing up', style: wmText(20, wm.deep, bold: true))),
            const SizedBox(height: 6),
            Text(
              'You\'ve shown up on $shownUp days, all counted. Missing a day never takes a gift away.',
              style: wmText(14, wm.text),
            ),
            const SizedBox(height: 8),
            for (final MapEntry(key: id, value: days) in showUpGifts.entries)
              if (shopItem(id) case final item?)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    shownUp >= days ? Icons.check_circle_rounded : Icons.card_giftcard_rounded,
                    color: shownUp >= days ? const Color(0xFF2FBF98) : wm.mist,
                  ),
                  title: Text(item.name, style: wmText(15, wm.ink, bold: true)),
                  trailing: Text(
                    shownUp >= days ? 'Yours' : '$days days',
                    style: wmText(14, shownUp >= days ? wm.deep : wm.pale, bold: shownUp >= days),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

String petAge(DateTime? createdAt, DateTime now) {
  if (createdAt == null) return '1 day';
  final days =
      DateTime(
        now.year,
        now.month,
        now.day,
      ).difference(DateTime(createdAt.year, createdAt.month, createdAt.day)).inDays +
      1;
  // A phone with its date set back mustn't make it younger than new.
  if (days < 1) return '1 day';
  if (days < 60) return days == 1 ? '1 day' : '$days days';
  final months = days ~/ 30;
  if (months < 24) return '$months months';
  return '${days ~/ 365} years';
}

String _height(double cm) => cm == cm.roundToDouble() ? '${cm.round()} cm' : '${cm.toStringAsFixed(1)} cm';

/// The white card with your axolotl's details, on its blue tabs.
class _PetCard extends StatelessWidget {
  const _PetCard({required this.profile, required this.stats, required this.now});

  /// The middle of the name and colour, and of the axolotl's head below.
  static const _nameCentre = 220.0;

  final UserProfile? profile;
  final PetStats? stats;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final p = profile;
    final label = wmText(13, wm.sky);
    final value = wmText(13, wm.deep, bold: true);

    Widget tab(double left, double top, double w, double h, Color color) => Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(30)),
      ),
    );

    Widget fact(IconData icon, Color tint, String name, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.15), shape: BoxShape.circle),
            child: Icon(icon, size: 11, color: tint),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '$name ', style: label),
                  TextSpan(text: text, style: value),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    return Stack(
      clipBehavior: Clip.none,
      children: [
        tab(264, 26, 47, 108, wm.deep),
        tab(264, 121, 47, 175, wm.panel),
        Positioned(
          left: 0,
          top: 26,
          width: 300,
          height: 270,
          child: DecoratedBox(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
          ),
        ),
        tab(125, 16, 50, 20, wm.deep),
        tab(140, 0, 20, 30, wm.sky),
        Positioned(
          left: 146,
          top: 4,
          child: Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          ),
        ),
        if (p != null) ...[
          Positioned(
            left: _nameCentre - 70,
            top: 58,
            width: 140,
            child: Column(
              children: [
                Text(
                  p.petName,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: wmText(20, wm.deep),
                ),
                Text(p.morph.label, style: wmText(14, wm.mist)),
              ],
            ),
          ),
          Positioned(
            left: 18,
            top: 104,
            width: 156,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                fact(Icons.cake_rounded, const Color(0xFFFF8A5B), 'Age:', petAge(p.createdAt, now)),
                fact(Icons.favorite_rounded, const Color(0xFFFF6FA0), 'Bond:', stats?.friendship ?? '...'),
                fact(Icons.person_rounded, const Color(0xFF8B7CF6), 'Human:', p.name),
                fact(
                  Icons.straighten_rounded,
                  const Color(0xFF2FBF98),
                  'Height:',
                  stats == null ? '...' : _height(stats!.heightCm),
                ),
                fact(
                  Icons.check_circle_rounded,
                  wm.deep,
                  'Goals done:',
                  stats == null ? '...' : '${stats!.goalsDone}',
                ),
                fact(
                  Icons.checkroom_rounded,
                  const Color(0xFFF5A524),
                  'Wearing:',
                  p.outfit.isEmpty ? 'Nothing yet' : p.outfit.items.map((a) => a.label).join(', '),
                ),
              ],
            ),
          ),
          // Under the name, lined up by its head.
          Positioned(
            left: _nameCentre - LivingAxo.headX(124),
            top: 140,
            child: LivingAxo(
              morph: p.morph,
              outfit: p.outfit,
              height: 124,
              growth: stats?.growth ?? 1,
              semanticLabel: '${p.petName}, your axolotl',
            ),
          ),
          // How grown up it is; opens every stage.
          if (stats case final stats?)
            Positioned(
              left: 12,
              top: 44,
              width: 132,
              height: 50,
              child: Semantics(
                button: true,
                label:
                    '${stats.stage.label}, level ${stats.stage.level} of ${AxoStage.values.length}. '
                    'See how ${p.petName} grows',
                onTap: () => showGrowingUpSheet(context, shownUp: stats.activeDays, profile: p),
                excludeSemantics: true,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => showGrowingUpSheet(context, shownUp: stats.activeDays, profile: p),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.spa_rounded, size: 15, color: Color(0xFF2FBF98)),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  stats.stage.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: wmText(14, wm.deep, bold: true),
                                ),
                              ),
                              Icon(Icons.chevron_right_rounded, size: 18, color: wm.pale),
                            ],
                          ),
                          Text(
                            'Level ${stats.stage.level} of ${AxoStage.values.length}',
                            maxLines: 1,
                            style: wmText(12, wm.pale),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ] else
          const Positioned(
            left: 0,
            top: 26,
            width: 300,
            height: 270,
            child: Center(child: CircularProgressIndicator()),
          ),
        Positioned(
          left: 128,
          top: 268,
          child: RoundIconButton(
            icon: Icons.edit_rounded,
            label: 'Edit Pet & Me',
            size: 34,
            onPressed: () => context.push(Routes.pet),
          ),
        ),
      ],
    );
  }
}

class _StreakBar extends StatelessWidget {
  const _StreakBar({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      label: '$streak day streak',
      excludeSemantics: true,
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          children: [
            const Icon(Icons.local_fire_department_rounded, size: 32, color: Color(0xFFFF8A3D)),
            const SizedBox(width: 6),
            if (streak == 0)
              Expanded(
                child: Text(
                  'One goal starts a new streak. Missed days regrow.',
                  style: wmText(14, wm.sky),
                  maxLines: 2,
                ),
              )
            else ...[
              Text('$streak', style: wmText(24, wm.ink)),
              const SizedBox(width: 8),
              Text('day streak', style: wmText(20, wm.sky)),
            ],
          ],
        ),
      ),
    );
  }
}

/// The diary: one entry at a time, newest first, with arrows to flip
/// through. Laid out to fit any screen width.
class _DiaryCard extends StatelessWidget {
  const _DiaryCard({
    required this.entries,
    required this.index,
    this.onOlder,
    this.onNewer,
    this.onNew,
    this.loading = false,
    this.failed = false,
  });

  /// Newest first.
  final List<JournalEntry> entries;
  final int index;
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;

  /// Opens a new diary entry.
  final VoidCallback? onNew;
  final bool loading;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final entry = entries.isEmpty ? null : entries[index];
    final hasOlder = index < entries.length - 1;
    final hasNewer = index > 0;

    final Widget content;
    if (loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (failed) {
      content = Center(
        child: Text(
          "Couldn't load your diary. Check your connection.",
          style: wmText(15, wm.text),
          textAlign: TextAlign.center,
        ),
      );
    } else if (entry == null) {
      content = Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(color: wm.foam, shape: BoxShape.circle),
                child: Icon(Icons.auto_stories_rounded, color: wm.deep, size: 28),
              ),
              const SizedBox(height: 12),
              Text('No entries yet', style: wmTitle(18, wm.deep)),
              const SizedBox(height: 4),
              Text(
                'Write a few lines about today.\nYour axolotl loves a good story.',
                style: wmText(14, wm.text),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(DateFormat('EEEE, d MMMM').format(entry.date), style: wmTitle(18, wm.deep))),
              Semantics(
                label: 'Mood: ${entry.mood.label}',
                child: Image.asset(entry.mood.asset, width: 32, height: 32),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Text(entry.text, style: wmText(15, wm.ink).copyWith(height: 1.45, fontWeight: FontWeight.w600)),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              RoundIconButton(
                icon: Icons.chevron_left_rounded,
                label: 'Older entry',
                size: 34,
                filled: false,
                onPressed: hasOlder ? onOlder : null,
              ),
              const SizedBox(width: 4),
              Text('${index + 1} of ${entries.length}', style: wmText(13, wm.pale)),
              const Spacer(),
              RoundIconButton(
                icon: Icons.edit_rounded,
                label: 'Edit this entry',
                size: 34,
                onPressed: () => context.push(Routes.entry(entry.id)),
              ),
              const SizedBox(width: 6),
              RoundIconButton(
                icon: Icons.chevron_right_rounded,
                label: 'Newer entry',
                size: 34,
                filled: false,
                onPressed: hasNewer ? onNewer : null,
              ),
            ],
          ),
        ],
      );
    }

    // The plus sits on the page's bottom edge, like the pencil on the pet
    // card. The space under the page keeps all of it tappable.
    const plus = 52.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // The coloured page edge peeking out on the right.
        Positioned(
          left: 0,
          top: 0,
          right: -6,
          bottom: plus / 2,
          child: DecoratedBox(
            decoration: BoxDecoration(color: wm.panel, borderRadius: BorderRadius.circular(24)),
          ),
        ),
        Container(
          width: double.infinity,
          height: double.infinity,
          margin: const EdgeInsets.only(bottom: plus / 2),
          padding: const EdgeInsets.fromLTRB(28, 14, 14, plus / 2 + 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.1), blurRadius: 14, offset: const Offset(0, 4))],
          ),
          child: content,
        ),
        // The binder rings down the left edge, from the original design,
        // spread evenly from top to bottom however tall the page is.
        Positioned(
          left: -8,
          top: 14,
          bottom: plus / 2 + 14,
          child: LayoutBuilder(
            builder: (context, box) {
              final rings = math.max(3, (box.maxHeight / 34).floor());
              return Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var i = 0; i < rings; i++)
                    Container(
                      width: 26,
                      height: 14,
                      decoration: BoxDecoration(color: wm.ink, borderRadius: BorderRadius.circular(8)),
                    ),
                ],
              );
            },
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Center(
            child: RoundIconButton(icon: Icons.add_rounded, label: 'New diary entry', size: plus, onPressed: onNew),
          ),
        ),
      ],
    );
  }
}
