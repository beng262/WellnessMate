import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/axo_avatar.dart';
import '../../core/widgets/feedback.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import 'add_goal_sheet.dart';
import 'goal.dart';
import 'goal_logic.dart';
import 'goal_repository.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _axo = GlobalKey<FloatingAxoState>();
  String? _bubble;

  // Writes land on the device straight away and sync when online, so the
  // screen never waits on the network. Failures are reported, not awaited.

  void _toggle(DayGoal item) {
    final done = !item.done;
    setState(() => _bubble = null); // let the axolotl react to the new progress
    if (done) {
      HapticFeedback.lightImpact();
      _axo.currentState?.hop();
    }
    ref
        .read(goalRepositoryProvider)
        .setDone(item.goal, day: ref.read(todayProvider), done: done)
        .catchError((Object e, StackTrace stack) => _failed(e, stack));
  }

  void _delete(Goal goal) {
    final repo = ref.read(goalRepositoryProvider);
    repo.delete(goal).catchError((Object e, StackTrace stack) => _failed(e, stack));
    showMessage(
      context,
      'Removed "${goal.title}"',
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => repo.restore(goal).catchError((Object e, StackTrace stack) => _failed(e, stack)),
      ),
    );
  }

  Future<void> _rename(Goal goal) async {
    final title = await showGoalTitleDialog(context, initial: goal.title);
    if (title == null || title == goal.title) return;
    ref.read(goalRepositoryProvider).rename(goal, title).catchError((Object e, StackTrace stack) => _failed(e, stack));
  }

  void _failed(Object error, StackTrace stack) {
    reportError(mounted ? context : null, error, stack, message: "Couldn't save that. Try again.");
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider);
    final goals = ref.watch(todayGoalsProvider);
    final streak = ref.watch(streakProvider);
    final now = ref.watch(clockProvider)();
    final p = switch (profile) {
      AsyncData(value: final UserProfile p) => p,
      _ => null,
    };
    final items = switch (goals) {
      AsyncData(:final value) => value,
      _ => const <DayGoal>[],
    };
    final doneCount = items.where((g) => g.done).length;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // two tabs have one; a shared tag breaks page transitions
        onPressed: () => showAddGoalSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Add goal'),
      ),
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _Header(
                  greeting: greetingFor(now),
                  name: p?.name ?? '',
                  streak: switch (streak) {
                    AsyncData(:final value) => value,
                    _ => null,
                  },
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              sliver: SliverToBoxAdapter(
                child: _Pond(
                  axoKey: _axo,
                  morph: p?.morph ?? AxoMorph.mist,
                  petName: p?.petName ?? UserProfile.defaultPetName,
                  bubble: _bubble ?? axoLine(p?.petName ?? UserProfile.defaultPetName, doneCount, items.length),
                  onTapAxo: () => setState(() => _bubble = tapLine(DateTime.now().millisecond)),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              sliver: SliverToBoxAdapter(
                child: _Progress(done: doneCount, total: items.length),
              ),
            ),
            switch (goals) {
              AsyncError() => SliverToBoxAdapter(
                child: ErrorView(onRetry: () => ref.invalidate(goalsProvider)),
              ),
              AsyncData() when items.isEmpty => const SliverToBoxAdapter(child: _EmptyGoals()),
              AsyncData() => SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
                sliver: SliverList.separated(
                  itemCount: items.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _GoalTile(
                      key: ValueKey(item.goal.id),
                      item: item,
                      onToggle: () => _toggle(item),
                      onDelete: () => _delete(item.goal),
                      onRename: () => _rename(item.goal),
                    );
                  },
                ),
              ),
              _ => const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
            },
          ],
        ),
      ),
    );
  }
}

String greetingFor(DateTime now) {
  final hour = now.hour;
  if (hour < 5) return 'Still up';
  if (hour < 12) return 'Good morning';
  if (hour < 18) return 'Good afternoon';
  return 'Good evening';
}

/// What the axolotl says about today's progress.
String axoLine(String petName, int done, int total) {
  if (total == 0) return 'Add a small goal and I\'ll cheer you on.';
  if (done == 0) return 'One little step is enough to start.';
  if (done == total) return 'All done! I\'m so proud of you.';
  if (done * 2 >= total) return 'Over halfway. The water feels warmer already.';
  return 'Nice start. I saw that!';
}

const _tapLines = [
  'Blub! Hi there.',
  'Did you drink some water today?',
  'You\'re doing better than you think.',
  'Resting counts too.',
  'I like it when you visit.',
];

String tapLine(int seed) => _tapLines[seed % _tapLines.length];

class _Header extends StatelessWidget {
  const _Header({required this.greeting, required this.name, required this.streak});

  final String greeting;
  final String name;
  final int? streak;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final pond = context.pond;
    return Row(
      children: [
        Expanded(
          child: Text(
            name.isEmpty ? greeting : '$greeting, $name',
            style: text.headlineSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (streak != null && streak! > 0)
          Semantics(
            label: '$streak day streak',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: pond.reward, borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.local_fire_department_outlined, size: 18, color: pond.onReward),
                  const SizedBox(width: 4),
                  Text(
                    streak == 1 ? '1 day' : '$streak days',
                    style: text.labelLarge?.copyWith(color: pond.onReward),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Pond extends StatelessWidget {
  const _Pond({
    required this.axoKey,
    required this.morph,
    required this.petName,
    required this.bubble,
    required this.onTapAxo,
  });

  final GlobalKey<FloatingAxoState> axoKey;
  final AxoMorph morph;
  final String petName;
  final String bubble;
  final VoidCallback onTapAxo;

  @override
  Widget build(BuildContext context) {
    final pond = context.pond;
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 240,
        color: pond.water,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 48,
              child: ColoredBox(color: pond.waterDeep),
            ),
            Positioned(
              left: 16,
              top: 16,
              right: 140,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomRight: Radius.circular(16),
                      bottomLeft: Radius.circular(4),
                    ),
                  ),
                  child: Text(bubble, style: Theme.of(context).textTheme.bodyMedium),
                ),
              ),
            ),
            Positioned(
              right: 28,
              bottom: 20,
              child: FloatingAxo(
                key: axoKey,
                morph: morph,
                height: 180,
                semanticLabel: '$petName the axolotl',
                onTap: onTapAxo,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text("Today's little steps", style: text.titleLarge)),
            if (total > 0) Text('$done of $total', style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
          ],
        ),
        if (total > 0) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: done / total),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOut,
              builder: (context, value, _) => LinearProgressIndicator(
                value: value,
                minHeight: 10,
                backgroundColor: context.pond.line,
                color: scheme.primary,
                semanticsLabel: '$done of $total goals done today',
                semanticsValue: '${(done * 100 / total).round()}',
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onDelete,
    required this.onRename,
  });

  final DayGoal item;
  final VoidCallback onToggle;
  final VoidCallback onDelete;
  final VoidCallback onRename;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final done = item.done;
    return Dismissible(
      key: ValueKey('dismiss-${item.goal.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(16)),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            child: Row(
              children: [
                Semantics(
                  checked: done,
                  label: item.goal.title,
                  excludeSemantics: true,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? scheme.primary : Colors.transparent,
                      border: Border.all(color: done ? scheme.primary : scheme.outline, width: 2),
                    ),
                    child: done ? Icon(Icons.check, size: 18, color: scheme.onPrimary) : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.goal.title,
                        style: text.bodyLarge?.copyWith(
                          decoration: done ? TextDecoration.lineThrough : null,
                          color: done ? scheme.onSurfaceVariant : scheme.onSurface,
                        ),
                      ),
                      if (item.goal.repeatsDaily)
                        Text('Every day', style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'More',
                  icon: Icon(Icons.more_horiz, color: scheme.onSurfaceVariant),
                  onSelected: (value) => value == 'rename' ? onRename() : onDelete(),
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'rename', child: Text('Rename')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      child: Text(
        'Start with something small, like a glass of water.',
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    );
  }
}
