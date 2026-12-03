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
import '../journal/journal_entry.dart';
import '../journal/journal_repository.dart';
import 'profile_repository.dart';
import 'user_profile.dart';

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

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.only(bottom: 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: BackArrowButton(onPressed: () => context.pop()),
                ),
              ),
              Center(
                child: scaled(328.4, 320.4, _PetCard(profile: profile, stats: stats, now: ref.watch(clockProvider)())),
              ),
              const SizedBox(height: 10),
              Center(child: scaled(290, 50, _StreakBar(streak: stats?.streak ?? 0))),
              const SizedBox(height: 15),
              Center(
                child: Semantics(header: true, child: Text('Diary', style: wmText(24, Colors.white, bold: true))),
              ),
              const SizedBox(height: 10),
              Center(
                child: scaled(
                  321,
                  260,
                  switch (entries) {
                    AsyncData(:final value) => _DiaryCard(
                      entries: value,
                      index: value.isEmpty ? 0 : _entry.clamp(0, value.length - 1),
                      onOlder: () => setState(() => _entry++),
                      onNewer: () => setState(() => _entry--),
                    ),
                    AsyncError() => const _DiaryCard(entries: [], index: 0, failed: true),
                    _ => const _DiaryCard(entries: [], index: 0, loading: true),
                  },
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: ImageButton(
                  asset: 'images/add2.png',
                  label: 'New diary entry',
                  width: 40,
                  onPressed: () => context.push(Routes.newEntry),
                ),
              ),
            ],
          ),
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
  if (days < 60) return days == 1 ? '1 day' : '$days days';
  final months = days ~/ 30;
  if (months < 24) return '$months months';
  return '${days ~/ 365} years';
}

String _height(double cm) => cm == cm.roundToDouble() ? '${cm.round()} cm' : '${cm.toStringAsFixed(1)} cm';

/// The white card with your axolotl's details, on its blue tabs.
class _PetCard extends StatelessWidget {
  const _PetCard({required this.profile, required this.stats, required this.now});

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
        Positioned(left: 146, top: 4, child: Image.asset('images/dot.png', width: 8, height: 8)),
        if (p != null) ...[
          Positioned(
            left: 150,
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
                  const Color(0xFF3D9BFF),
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
          Positioned(
            left: 160,
            top: 140,
            child: LivingAxo(
              morph: p.morph,
              outfit: p.outfit,
              height: 124,
              semanticLabel: '${p.petName}, your axolotl',
            ),
          ),
          Positioned(
            left: 18,
            top: 46,
            width: 120,
            child: Text(
              'Finish goals to help ${p.petName} grow!',
              style: wmText(13, wm.pale),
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
          left: 135,
          top: 275,
          child: ImageButton(
            asset: 'images/edit.png',
            label: 'Edit Pet & Me',
            width: 30,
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
            Text('$streak', style: wmText(24, wm.ink)),
            const SizedBox(width: 8),
            Text('day streak!!', style: wmText(20, wm.sky)),
          ],
        ),
      ),
    );
  }
}

/// The diary page: one entry at a time, with arrows to flip through.
class _DiaryCard extends StatelessWidget {
  const _DiaryCard({
    required this.entries,
    required this.index,
    this.onOlder,
    this.onNewer,
    this.loading = false,
    this.failed = false,
  });

  /// Newest first.
  final List<JournalEntry> entries;
  final int index;
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;
  final bool loading;
  final bool failed;

  static const _height = 260.0;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final entry = entries.isEmpty ? null : entries[index];
    final hasOlder = index < entries.length - 1;
    final hasNewer = index > 0;
    final text = wmText(14, wm.sky);

    Widget bar(double left, double top, double w, double h, Color color, [double r = 20]) => Positioned(
      left: left,
      top: top,
      width: w,
      height: h,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(r)),
      ),
    );

    final String message;
    if (loading) {
      message = '';
    } else if (failed) {
      message = "Couldn't load your diary. Check your connection.";
    } else if (entry == null) {
      message = 'No diary entries yet.\nTap + below to write about your day. Your axolotl loves a good story.';
    } else {
      message = entry.text;
    }

    return Stack(
      children: [
        bar(274, 0, 47, _height, wm.deep),
        bar(270, 0, 47, _height, wm.panel),
        bar(15, 0, 295, _height, Colors.white),
        for (final top in const [30.0, 60.0, 90.0, 120.0]) bar(0, top, 30, 20, wm.ink, 30),
        if (entry != null) ...[
          Positioned(
            left: 40,
            top: 12,
            child: Text(DateFormat('E dd MMM').format(entry.date), style: wmText(20, wm.ink)),
          ),
          Positioned(
            left: 258,
            top: 10,
            child: Semantics(
              label: 'Mood: ${entry.mood.label}',
              child: Image.asset(entry.mood.asset, width: 36, height: 36),
            ),
          ),
        ],
        Positioned(
          left: 45,
          top: 63,
          width: 226,
          height: 130,
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : Scrollbar(
                  thumbVisibility: entry != null && entry.text.length > 300,
                  radius: const Radius.circular(20),
                  child: SingleChildScrollView(child: Text(message, style: text)),
                ),
        ),
        if (hasOlder)
          Positioned(
            left: 8,
            bottom: 4,
            child: ImageButton(asset: 'images/backl.png', label: 'Older entry', width: 30, onPressed: onOlder),
          ),
        if (hasNewer)
          Positioned(
            left: 266,
            bottom: 4,
            child: ImageButton(asset: 'images/backr.png', label: 'Newer entry', width: 30, onPressed: onNewer),
          ),
        if (entry != null)
          Positioned(
            left: 138,
            bottom: 4,
            child: ImageButton(
              asset: 'images/edit.png',
              label: 'Edit this entry',
              width: 30,
              onPressed: () => context.push(Routes.entry(entry.id)),
            ),
          ),
      ],
    );
  }
}
