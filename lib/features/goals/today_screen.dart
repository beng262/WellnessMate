import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/axo_painter.dart';
import '../../core/axo/living_axo.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../../core/widgets/wm_icons.dart';
import '../auth/auth_repository.dart';
import '../care/care.dart';
import '../friends/friends_repository.dart';
import '../care/care_sheet.dart';
import '../journal/journal_entry.dart';
import '../profile/profile_repository.dart';
import '../profile/user_profile.dart';
import '../room/furniture.dart';
import '../room/jelly_buddy.dart';
import '../room/room_view.dart';
import '../settings/settings_drawer.dart';
import '../shop/catalog.dart';
import 'add_goal_screen.dart';
import 'goal.dart';
import 'goal_look.dart';
import 'goal_logic.dart';
import 'goal_repository.dart';
import 'habit_sheets.dart';
import 'habits.dart';
import '../../core/theme/comfort_settings.dart';

/// Home: your axolotl's room, today's goals, and the bar along the bottom.
class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _axo = GlobalKey<LivingAxoState>();
  String? _bubble;
  Timer? _bubbleTimer;
  bool _greeted = false;

  /// With one goal at a time on, the rest of the list was asked for.
  bool _showAll = false;

  /// A gift or graduation sheet is up.
  bool _sheetUp = false;

  /// One thing at a time: a gift for showing up, else a goal that has
  /// become a habit. Each is offered once.
  Future<void> _offerMilestones() async {
    if (_sheetUp || !mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    final stats = ref.read(petStatsProvider).value;
    final profile = ref.read(profileProvider).value;
    if (stats == null || profile == null) return;
    final seen = ref.read(giftsSeenProvider);
    final fresh = giftsEarned(stats.activeDays).where((g) => g.giftAt! > seen).toList();
    if (fresh.isNotEmpty) {
      _sheetUp = true;
      ref.read(giftsSeenProvider.notifier).set(fresh.last.giftAt!);
      Buzz.medium();
      await showGiftSheet(context, fresh, shownUp: stats.activeDays, profile: profile);
      _sheetUp = false;
      return;
    }
    final offered = ref.read(graduationOfferedProvider);
    final ready = ref.read(readyToGraduateProvider).where((g) => !offered.contains(g.id));
    if (ready.isNotEmpty) {
      _sheetUp = true;
      ref.read(graduationOfferedProvider.notifier).add(ready.first.id);
      await _graduate(ready.first);
      _sheetUp = false;
    }
  }

  Future<void> _graduate(Goal goal) async {
    final days = ref.read(allDaysProvider).value ?? const <DayRecord>[];
    final count = daysDoneRecently(goal.id, days, ref.read(todayProvider));
    final yes = await showGraduateSheet(context, goal, count, petName: _petName);
    if (yes != true || !mounted) return;
    Buzz.medium();
    _axo.currentState?.celebrate();
    _say('"${goal.title}" is all yours now. I\'m so proud of you!');
    final repo = ref.read(goalRepositoryProvider);
    repo.graduate(goal).catchError((Object e, StackTrace stack) => _failed(e, stack));
    showMessage(
      context,
      '"${goal.title}" graduated to your habits',
      above: _aboveBar,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => repo.graduate(goal, back: true).catchError((Object e, StackTrace stack) => _failed(e, stack)),
      ),
    );
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    super.dispose();
  }

  void _say(String line) {
    _bubbleTimer?.cancel();
    setState(() => _bubble = line);
    _axo.currentState?.talk(math.min(2.4, 0.5 + line.length * 0.045));
    _bubbleTimer = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  // Writes land on the device straight away and sync when online, so the
  // screen never waits on the network. Failures are reported, not awaited.

  void _complete(DayGoal item, List<DayGoal> all) {
    Buzz.light();
    _axo.currentState?.celebrate();
    final done = all.where((g) => g.done).length + 1;
    _say(axoLine(_petName, done, all.length));
    final repo = ref.read(goalRepositoryProvider);
    final day = ref.read(todayProvider);
    repo.setDone(item.goal, day: day, done: true).catchError((Object e, StackTrace stack) => _failed(e, stack));
    showMessage(
      context,
      '"${item.goal.title}" done! +$dropsPerGoal drops',
      above: _aboveBar,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => repo
            .setDone(item.goal, day: day, done: false)
            .catchError((Object e, StackTrace stack) => _failed(e, stack)),
      ),
    );
  }

  void _delete(Goal goal) {
    final repo = ref.read(goalRepositoryProvider);
    repo.delete(goal).catchError((Object e, StackTrace stack) => _failed(e, stack));
    showMessage(
      context,
      'Removed "${goal.title}"',
      above: _aboveBar,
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

  /// Snackbars float just above the bottom bar.
  double get _aboveBar =>
      math.max(16.0, MediaQuery.paddingOf(context).bottom) + 60 - MediaQuery.paddingOf(context).bottom + 10;

  /// Leaves home: drops any note about the last goal first.
  void _open(String route) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    context.push(route);
  }

  String get _petName => switch (ref.read(profileProvider)) {
    AsyncData(value: final UserProfile p) => p.petName,
    _ => UserProfile.defaultPetName,
  };

  /// Opens the care sheet and acts out whatever was picked.
  Future<void> _openCare() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final choice = await showCareSheet(context);
    if (!mounted || choice == null) return;
    if (choice == CareChoice.breathe) {
      context.push(Routes.breathe);
      return;
    }
    _care(needFor(choice)!);
  }

  void _care(Need need) {
    Buzz.light();
    final axo = _axo.currentState;
    switch (need) {
      case Need.snack:
        axo?.eat();
      case Need.bath:
        axo?.bathe();
      case Need.play:
        axo?.play();
    }
    _say(need.line);
    final uid = ref.read(currentUidProvider);
    if (uid != null) {
      ref.read(profileRepositoryProvider).care(uid, need).catchError((Object e, StackTrace stack) => _failed(e, stack));
    }
  }

  void _checkIn(Mood mood) {
    Buzz.select();
    final day = ref.read(todayProvider);
    ref
        .read(goalRepositoryProvider)
        .setMood(day, mood.name)
        .catchError((Object e, StackTrace stack) => _failed(e, stack));
    _say(moodLine(mood));
    if (mood == Mood.loving || mood == Mood.happy) _axo.currentState?.play();
  }

  void _setRest(bool rest) {
    final day = ref.read(todayProvider);
    ref.read(goalRepositoryProvider).setRest(day, rest).catchError((Object e, StackTrace stack) => _failed(e, stack));
    if (rest) _say('Rest day it is. I\'ll nap with you.');
  }

  void _tapAxo() {
    final drops = ref.read(dropsProvider) ?? 0;
    if (!ref.read(shopVisitedProvider) && drops >= 60) {
      _say('Psst... tap your drops up there to visit the market!');
    } else {
      _say(tapLine(DateTime.now().millisecond));
    }
  }

  final _shownCheers = <String>{};
  Map<String, Object?>? _publishedCard;

  /// A cheer from a friend: the axolotl passes it on, then it's cleared.
  void _receive(List<ReceivedCheer> cheers) {
    final uid = ref.read(currentUidProvider);
    for (final c in cheers) {
      if (!_shownCheers.add(c.id)) continue;
      _say('${c.fromName} sent you ${c.kind.label}: ${c.kind.message}');
      _axo.currentState?.celebrate();
      if (uid != null) {
        ref.read(friendsRepositoryProvider).clearCheer(uid, c.id).catchError((Object e, StackTrace s) => _failed(e, s));
      }
      break;
    }
  }

  /// Friends see your axolotl as it is now: republished when it changes,
  /// and only once you've opened Friends (that's when you get a code).
  void _refreshCard() {
    final uid = ref.read(currentUidProvider);
    final profile = ref.read(profileProvider).value;
    final stats = ref.read(petStatsProvider).value;
    if (uid == null || profile?.friendCode == null || stats == null) return;
    final card = FriendCard.of(profile!, streak: stats.streak, weekDays: stats.weekDays);
    final map = card.toMap();
    if (_publishedCard != null && mapEquals(map, _publishedCard)) return;
    _publishedCard = map;
    ref
        .read(friendsRepositoryProvider)
        .publish(uid, card)
        .catchError((Object e, StackTrace s) => reportError(null, e, s));
  }

  @override
  Widget build(BuildContext context) {
    // Cheers wait until home is on screen, so none plays unseen.
    final cheers = ref.watch(cheersProvider).value;
    if (cheers != null && cheers.isNotEmpty && (ModalRoute.of(context)?.isCurrent ?? true)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _receive(cheers);
      });
    }
    ref.listen(profileProvider, (_, _) => _refreshCard());
    ref.listen(petStatsProvider, (_, _) => _refreshCard());
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerMilestones());
    final profile = switch (ref.watch(profileProvider)) {
      AsyncData(value: final UserProfile p) => p,
      _ => null,
    };
    final goals = ref.watch(todayGoalsProvider);
    final now = ref.watch(clockProvider)();
    final items = switch (goals) {
      AsyncData(:final value) => value,
      _ => const <DayGoal>[],
    };
    final left = items.where((g) => !g.done).toList();
    final doneCount = items.length - left.length;
    final petName = profile?.petName ?? UserProfile.defaultPetName;
    final today = ref.watch(todayProvider);
    final record = ref.watch(dayRecordProvider(today)).value;
    final restDay = record?.rest ?? false;
    final wants = profile?.care.wants(now);
    final skippedCheckIn = ref.watch(checkInSkippedProvider) == today;
    final morph = profile?.morph ?? AxoMorph.mist;
    final outfit = profile?.outfit ?? AxoOutfit.none;

    final comfort = ref.watch(comfortProvider);
    if (!_greeted && profile != null) {
      _greeted = true;
      // A quiet axolotl doesn't speak first.
      if (!comfort.quietAxo) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _say('${greetingFor(now)}, ${profile.name}!');
        });
      }
    }

    final wm = context.wm;
    // The goals sit on the floor, so their heading takes a colour that reads
    // on it: white on a dark floor.
    final floor = RoomColors(wm, profile?.room ?? RoomSetup.starter).floor;
    final onFloor = floor.computeLuminance() < 0.35 ? Colors.white : wm.deep;
    final media = MediaQuery.of(context);
    final barBottom = math.max(16.0, media.padding.bottom);

    return Scaffold(
      key: _scaffold,
      drawer: const SettingsDrawer(),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [wm.track, wm.sky],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            final layout = RoomLayout(size, media.padding.top);
            final axoHeight = 130 * layout.scale;
            final axoWidth = axoHeight * LivingAxo.aspectRatio;
            final feet = layout.axoFeet;
            final axoTop = feet.dy - 0.9795 * axoHeight;
            final buddy = layout.at(230.6, 266);
            final contentWidth = math.min(size.width, 460.0);
            final side = (size.width - contentWidth) / 2 + 15;

            return Stack(
              children: [
                Positioned.fill(
                  child: RoomView(setup: profile?.room ?? RoomSetup.starter, morph: morph, outfit: outfit),
                ),
                Positioned(
                  left: buddy.dx,
                  top: buddy.dy,
                  child: JellyBuddy(scale: layout.scale),
                ),
                Positioned(
                  left: feet.dx - LivingAxo.headX(axoHeight),
                  top: axoTop,
                  child: LivingAxo(
                    key: _axo,
                    morph: morph,
                    outfit: outfit,
                    height: axoHeight,
                    semanticLabel: '$petName, your axolotl. Tap to say hi.',
                    excited: items.isNotEmpty && left.isEmpty,
                    sleepy: now.hour >= 23 || now.hour < 6 || restDay,
                    shadow: RoomColors(wm, profile?.room ?? RoomSetup.starter).floorShade,
                    onTap: _tapAxo,
                  ),
                ),

                // When a need is low, a little thought bubble says so. Tap it
                // to look after it straight away.
                if (wants != null && _bubble == null && !comfort.quietAxo)
                  Positioned(
                    left: feet.dx + axoWidth * 0.3,
                    top: axoTop - 6,
                    child: _ThoughtBubble(need: wants, onTap: () => _care(wants)),
                  ),

                // What the axolotl says.
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: size.height - axoTop + 2,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: animation, alignment: Alignment.bottomCenter, child: child),
                      ),
                      child: _bubble == null
                          ? const SizedBox.shrink()
                          : _SpeechBubble(key: ValueKey(_bubble), text: _bubble!),
                    ),
                  ),
                ),

                // Today's goals.
                Positioned(
                  left: side,
                  right: side,
                  top: layout.bottom,
                  bottom: 0,
                  child: switch (goals) {
                    AsyncError() => ErrorView(onRetry: () => ref.invalidate(goalsProvider), light: true),
                    AsyncData() => _Goals(
                      left: left,
                      doneCount: doneCount,
                      total: items.length,
                      petName: petName,
                      now: now,
                      restDay: restDay,
                      checkIn: record != null && record.mood == null && !skippedCheckIn && !restDay
                          ? _CheckInCard(
                              petName: petName,
                              onMood: _checkIn,
                              onSkip: () => ref.read(checkInSkippedProvider.notifier).skip(today),
                            )
                          : (_lowMood(record?.mood) && !restDay
                                ? _GentleCard(
                                    onBreathe: () => _open(Routes.breathe),
                                    onRest: () => _setRest(true),
                                  )
                                : null),
                      bottomPadding: barBottom + 92,
                      onComplete: (item) => _complete(item, items),
                      onRename: (item) => _rename(item.goal),
                      onDelete: (item) => _delete(item.goal),
                      onFocus: (item) => _open(Routes.focusOn(item.goal.id)),
                      habits: {for (final g in ref.watch(readyToGraduateProvider)) g.id},
                      onGraduate: (item) => _graduate(item.goal),
                      oneAtATime: comfort.oneAtATime && !_showAll,
                      onShowAll: () => setState(() => _showAll = true),
                      ink: onFloor,
                    ),
                    _ => const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                    ),
                  },
                ),

                Positioned(
                  top: media.padding.top + 2,
                  left: 2,
                  child: _TapIcon(
                    label: 'Menu',
                    onTap: () => _scaffold.currentState?.openDrawer(),
                    child: const VectorIcon(WmIcon.burger, size: 25, color: Colors.white),
                  ),
                ),
                Positioned(
                  top: media.padding.top + 8,
                  right: 12,
                  child: Row(
                    children: [
                      if (!comfort.hideStreaks) ...[
                        _StreakChip(
                          days: ref.watch(petStatsProvider).value?.streak,
                          onTap: () => _open(Routes.profile),
                        ),
                        const SizedBox(width: 8),
                      ],
                      _DropsPill(
                        drops: ref.watch(dropsProvider),
                        hint: !ref.watch(shopVisitedProvider),
                        onTap: () => _open(Routes.market),
                      ),
                    ],
                  ),
                ),

                // The bar along the bottom.
                Positioned(
                  bottom: barBottom,
                  left: side,
                  right: side,
                  child: _BottomBar(
                    onCalendar: () => _open(Routes.calendar),
                    onMarket: () => _open(Routes.market),
                    onAdd: () => _open(Routes.newGoal),
                    onCare: _openCare,
                    onProfile: () => _open(Routes.profile),
                  ),
                ),
              ],
            );
          },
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
  if (done >= total) return 'All done! I\'m so proud of you.';
  if (done * 2 >= total) return 'Over halfway. The water feels warmer already.';
  return 'Nice start. I saw that!';
}

const _tapLines = [
  'Blub! Hi there.',
  'Did you drink some water today?',
  'You\'re doing better than you think.',
  'Resting counts too.',
  'I like it when you visit.',
  'Jelly says hi too!',
  'Fancy a new hat? The market has lots.',
];

String tapLine(int seed) => _tapLines[seed % _tapLines.length];

bool _lowMood(String? mood) => mood == Mood.sad.name || mood == Mood.crying.name;

/// What the axolotl says back when you share how you feel.
String moodLine(Mood mood) => switch (mood) {
  Mood.loving => 'Love that! Let\'s carry it gently through the day.',
  Mood.happy => 'Yay! I\'m happy too.',
  Mood.neutral => 'Okay is okay. Small steps today.',
  Mood.sad => 'Thanks for telling me. One small thing is plenty today.',
  Mood.crying => 'I\'m here with you. Want to breathe together, or rest?',
};

/// Remembers, per day, that the morning check-in was skipped.
final checkInSkippedProvider = NotifierProvider<CheckInSkipped, String?>(CheckInSkipped.new);

class CheckInSkipped extends Notifier<String?> {
  static const _key = 'check_in_skipped';

  @override
  String? build() => ref.watch(sharedPreferencesProvider).getString(_key);

  void skip(String day) {
    state = day;
    ref.read(sharedPreferencesProvider).setString(_key, day);
  }
}

/// "How are you feeling today?", once a day, above the goals.
class _CheckInCard extends StatelessWidget {
  const _CheckInCard({required this.petName, required this.onMood, required this.onSkip});

  final String petName;
  final ValueChanged<Mood> onMood;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('How are you feeling today?', style: wmTitle(16, wm.deep))),
              IconTap(icon: Icons.close_rounded, label: 'Not today', size: 18, color: wm.pale, onPressed: onSkip),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final mood in Mood.values)
                  Semantics(
                    button: true,
                    label: mood.label,
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => onMood(mood),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(14)),
                        child: Image.asset(mood.asset, width: 34, height: 34),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// On a hard day: a gentle nudge towards a breather or a rest day.
class _GentleCard extends StatelessWidget {
  const _GentleCard({required this.onBreathe, required this.onRest});

  final VoidCallback onBreathe;
  final VoidCallback onRest;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    Widget action(IconData icon, String label, Color color, VoidCallback onTap) => Expanded(
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(label, style: wmText(14, color, bold: true)),
              ],
            ),
          ),
        ),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Go easy on yourself today', style: wmTitle(16, wm.deep)),
          const SizedBox(height: 2),
          Text('Hard days count too. One small thing is plenty.', style: wmText(13, wm.text)),
          const SizedBox(height: 10),
          Row(
            children: [
              action(Icons.air_rounded, 'Breathe', const Color(0xFF2FBF98), onBreathe),
              const SizedBox(width: 8),
              action(Icons.bedtime_rounded, 'Rest day', const Color(0xFF6C6FE0), onRest),
            ],
          ),
        ],
      ),
    );
  }
}

/// A small thought bubble with the need the axolotl has in mind.
class _ThoughtBubble extends StatefulWidget {
  const _ThoughtBubble({required this.need, required this.onTap});

  final Need need;
  final VoidCallback onTap;

  @override
  State<_ThoughtBubble> createState() => _ThoughtBubbleState();
}

class _ThoughtBubbleState extends State<_ThoughtBubble> with SingleTickerProviderStateMixin {
  late final _bob = AnimationController(vsync: this, duration: const Duration(seconds: 2));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context) && !_bob.isAnimating) _bob.repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final need = widget.need;
    return Semantics(
      button: true,
      label: '${need.label}? ${need.verb}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _bob,
          builder: (context, child) => Transform.translate(offset: Offset(0, -4 * _bob.value), child: child),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 2)),
                  ],
                ),
                child: Icon(need.icon, size: 22, color: need.color),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 4, top: 2),
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 0, top: 1),
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A finger-sized tap target around a small icon.
class _TapIcon extends StatelessWidget {
  const _TapIcon({required this.label, required this.onTap, required this.child});

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkResponse(
          onTap: onTap,
          radius: 26,
          child: SizedBox(width: 48, height: 48, child: Center(child: child)),
        ),
      ),
    );
  }
}

/// Days in a row with a goal done, next to the drops.
class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.days, required this.onTap});

  final int? days;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final d = days ?? 0;
    return Semantics(
      button: true,
      label: '$d day streak',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 34,
          padding: const EdgeInsets.only(left: 8, right: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              Icon(
                Icons.local_fire_department_rounded,
                size: 20,
                color: d > 0 ? const Color(0xFFFF8A3D) : wm.mist,
              ),
              const SizedBox(width: 3),
              Text('$d', style: wmText(16, d > 0 ? const Color(0xFFE86A1F) : wm.pale, bold: true)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Your drops, top right. Bounces and shows "+10" when it goes up; a dot
/// hints at the market until it's been opened.
class _DropsPill extends StatefulWidget {
  const _DropsPill({required this.drops, required this.hint, required this.onTap});

  final int? drops;
  final bool hint;
  final VoidCallback onTap;

  @override
  State<_DropsPill> createState() => _DropsPillState();
}

class _DropsPillState extends State<_DropsPill> with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  int _gained = 0;

  @override
  void didUpdateWidget(_DropsPill old) {
    super.didUpdateWidget(old);
    final before = old.drops, now = widget.drops;
    if (before != null && now != null && now > before && !MediaQuery.disableAnimationsOf(context)) {
      _gained = now - before;
      _bounce.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final drops = widget.drops;
    return Semantics(
      button: true,
      label: drops == null ? 'Drops. Open the market' : '$drops drops. Open the market',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _bounce,
          builder: (context, child) {
            final u = _bounce.value;
            final pop = u == 0 ? 0.0 : math.sin(math.min(1, u * 3) * math.pi) * 0.12;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Transform.scale(scale: 1 + pop, child: child),
                if (u > 0 && u < 1)
                  Positioned(
                    right: 10,
                    top: 38 + 16 * (1 - u),
                    child: Opacity(
                      opacity: (u < 0.15 ? u / 0.15 : (1 - u) / 0.85).clamp(0.0, 1.0),
                      child: Text(
                        '+$_gained',
                        style: wmText(17, Colors.white, bold: true).copyWith(
                          shadows: [Shadow(color: wm.deep.withValues(alpha: 0.4), blurRadius: 4)],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 34,
                constraints: const BoxConstraints(minWidth: 62),
                padding: const EdgeInsets.only(left: 14, right: 10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(17),
                  boxShadow: [
                    BoxShadow(color: wm.deep.withValues(alpha: 0.12), blurRadius: 8, offset: const Offset(0, 2)),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: (drops ?? 0).toDouble()),
                      duration: const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => Text(
                        drops == null ? '...' : '${value.round()}',
                        style: wmText(16, wm.tint(const Color(0xFF0054A3))),
                      ),
                    ),
                    const SizedBox(width: 5),
                    VectorIcon(WmIcon.drop, size: 18, color: wm.tint(const Color(0xFF2595FF))),
                  ],
                ),
              ),
              if (widget.hint)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF7FA8),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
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

class _SpeechBubble extends StatelessWidget {
  const _SpeechBubble({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      liveRegion: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 260),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: wm.deep.withValues(alpha: 0.12), blurRadius: 10, offset: const Offset(0, 3)),
              ],
            ),
            child: Text(text, textAlign: TextAlign.center, style: wmText(16, wm.ink)),
          ),
          CustomPaint(size: const Size(16, 8), painter: _BubbleTail()),
        ],
      ),
    );
  }
}

class _BubbleTail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Goals extends StatelessWidget {
  const _Goals({
    required this.left,
    required this.doneCount,
    required this.total,
    required this.petName,
    required this.now,
    required this.restDay,
    required this.checkIn,
    required this.bottomPadding,
    required this.onComplete,
    required this.onRename,
    required this.onDelete,
    required this.onFocus,
    required this.habits,
    required this.onGraduate,
    required this.oneAtATime,
    required this.onShowAll,
    required this.ink,
  });

  final List<DayGoal> left;
  final int doneCount;
  final int total;
  final String petName;
  final DateTime now;
  final bool restDay;

  /// The morning check-in, or a gentle nudge on a hard day.
  final Widget? checkIn;
  final double bottomPadding;
  final ValueChanged<DayGoal> onComplete;
  final ValueChanged<DayGoal> onRename;
  final ValueChanged<DayGoal> onDelete;
  final ValueChanged<DayGoal> onFocus;

  /// Goals that have become habits and can graduate.
  final Set<String> habits;
  final ValueChanged<DayGoal> onGraduate;

  /// Show only the next goal, with how many wait behind it.
  final bool oneAtATime;
  final VoidCallback onShowAll;

  /// The heading's colour, chosen to read on the floor.
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final shown = oneAtATime && left.length > 1 ? left.take(1).toList() : left;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _ProgressCard(done: doneCount, total: total, petName: petName, restDay: restDay),
        const SizedBox(height: 14),
        ?checkIn,
        if (left.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    restDay
                        ? 'Rest day'
                        : (oneAtATime && left.length > 1
                              ? 'Next up'
                              : (left.length == 1 ? '1 goal left' : '${left.length} goals left')),
                    style: wmTitle(18, ink),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (restDay) ...[
                  const SizedBox(width: 6),
                  const Icon(Icons.bedtime_rounded, size: 18, color: Color(0xFF6C6FE0)),
                ],
                const SizedBox(width: 8),
                Text(DateFormat('EEE, d MMM').format(now), style: wmText(13, ink.withValues(alpha: 0.8))),
              ],
            ),
          ),
        Expanded(
          child: left.isEmpty
              ? Padding(
                  padding: EdgeInsets.only(bottom: bottomPadding),
                  child: Center(
                    child: _AllDone(nothingYet: total == 0, petName: petName),
                  ),
                )
              : ListView.builder(
                  padding: EdgeInsets.fromLTRB(0, 2, 0, bottomPadding),
                  itemCount: shown.length + (shown.length < left.length ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == shown.length) {
                      final more = left.length - shown.length;
                      return Center(
                        child: TextButton(
                          onPressed: onShowAll,
                          child: Text(
                            more == 1 ? '1 more after this · Show it' : '$more more after this · Show them',
                            style: wmText(14, ink, bold: true),
                          ),
                        ),
                      );
                    }
                    final item = shown[index];
                    return _GoalPill(
                      key: ValueKey(item.goal.id),
                      goal: item.goal,
                      onComplete: () => onComplete(item),
                      onRename: () => onRename(item),
                      onDelete: () => onDelete(item),
                      onFocus: () => onFocus(item),
                      habit: habits.contains(item.goal.id),
                      onGraduate: () => onGraduate(item),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _AllDone extends StatelessWidget {
  const _AllDone({required this.nothingYet, required this.petName});

  final bool nothingYet;
  final String petName;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VectorIcon(WmIcon.sparkle, size: 26, color: wm.text),
          const SizedBox(height: 6),
          Text(nothingYet ? 'No goals yet!' : 'All done for today!', style: wmText(20, wm.ink, bold: true)),
          const SizedBox(height: 2),
          Text(
            nothingYet ? 'Tap + to add your first one.' : '$petName is so proud of you.',
            textAlign: TextAlign.center,
            style: wmText(15, wm.text),
          ),
        ],
      ),
    );
  }
}

/// How today is going: the bar fills from the right as goals get done.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.done, required this.total, required this.petName, required this.restDay});

  final int done;
  final int total;
  final String petName;
  final bool restDay;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final progress = total == 0 ? 0.0 : done / total;
    final complete = total > 0 && done >= total;

    return Semantics(
      label: '$done of $total goals done today',
      excludeSemantics: true,
      // As in the Figma design: a light card, the white bar across it with
      // the stars and count at its left end, and the fill coming in from the
      // right.
      child: Container(
        height: 62,
        decoration: BoxDecoration(color: wm.track, borderRadius: BorderRadius.circular(20)),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Container(
                height: 22,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(11)),
                child: LayoutBuilder(
                  builder: (context, c) {
                    // The fill runs the whole bar, in from the right. Where it
                    // passes under the stars and count they turn white: a
                    // white copy is shown clipped to the fill.
                    final target = progress == 0 ? 0.0 : math.max(16.0, c.maxWidth * progress);
                    Widget label(Color color) => Row(
                      children: [
                        const SizedBox(width: 5),
                        VectorIcon(WmIcon.sparkle, size: 12, color: color),
                        const SizedBox(width: 4),
                        Text('$done/$total', style: wmText(12, color, bold: true)),
                      ],
                    );
                    return TweenAnimationBuilder<double>(
                      tween: Tween(end: target),
                      duration: const Duration(milliseconds: 500),
                      curve: Curves.easeOutCubic,
                      builder: (context, fill, _) => Stack(
                        children: [
                          Positioned.fill(child: label(wm.text)),
                          Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            width: fill,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [wm.bar, wm.deep]),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.topCenter,
                              padding: const EdgeInsets.fromLTRB(6, 3, 6, 0),
                              child: fill > 14
                                  ? Container(
                                      height: 3,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.45),
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          Positioned.fill(
                            child: ClipRect(
                              clipper: _FromRight(fill),
                              child: label(Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            const Spacer(),
            Container(
              height: 21,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: wm.foam,
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(20)),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      restDay
                          ? 'Rest day. No goals needed, $petName is resting too.'
                          : (complete
                                ? '$petName grew a little today!'
                                : 'Finish your goals daily for $petName to grow'),
                      style: wmText(11, wm.text),
                    ),
                    const SizedBox(width: 5),
                    VectorIcon(WmIcon.grow, size: 11, color: wm.text),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One goal: a coloured icon for what it's about, its reward, and a tick
/// that bursts into sparkles before the goal leaves the list. The dots open
/// focus, rename and delete; swiping left deletes too.
class _GoalPill extends StatefulWidget {
  const _GoalPill({
    super.key,
    required this.goal,
    required this.onComplete,
    required this.onRename,
    required this.onDelete,
    required this.onFocus,
    this.habit = false,
    required this.onGraduate,
  });

  final Goal goal;

  /// Done most days for four weeks: offer to graduate it.
  final bool habit;
  final VoidCallback onGraduate;
  final VoidCallback onComplete;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  /// Opens the focus timer for this goal.
  final VoidCallback onFocus;

  @override
  State<_GoalPill> createState() => _GoalPillState();
}

class _GoalPillState extends State<_GoalPill> with SingleTickerProviderStateMixin {
  late final _done = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  bool _finishing = false;

  @override
  void dispose() {
    _done.dispose();
    super.dispose();
  }

  Future<void> _tick() async {
    if (_finishing) return;
    _finishing = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onComplete();
      return;
    }
    await _done.forward();
    if (mounted) widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final goal = widget.goal;
    final look = goalLook(goal.title);
    final dropColor = wm.tint(const Color(0xFF2595FF));
    return Dismissible(
      key: ValueKey('dismiss-${goal.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => widget.onDelete(),
      background: const SizedBox.shrink(),
      child: AnimatedBuilder(
        animation: _done,
        builder: (context, child) {
          final leave = Curves.easeIn.transform(((_done.value - 0.55) / 0.45).clamp(0.0, 1.0));
          return Opacity(
            opacity: 1 - leave,
            child: Transform.translate(offset: Offset(40 * leave, 0), child: child),
          );
        },
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: wm.deep.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3))],
          ),
          child: Row(
            children: [
              PopupMenuButton<String>(
                tooltip: 'More for "${goal.title}"',
                padding: EdgeInsets.zero,
                onSelected: (value) => switch (value) {
                  'focus' => widget.onFocus(),
                  'rename' => widget.onRename(),
                  'graduate' => widget.onGraduate(),
                  _ => widget.onDelete(),
                },
                itemBuilder: (context) => [
                  if (widget.habit) const PopupMenuItem(value: 'graduate', child: Text("It's a habit now: graduate")),
                  const PopupMenuItem(value: 'focus', child: Text('Focus on this')),
                  const PopupMenuItem(value: 'rename', child: Text('Rename')),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
                child: SizedBox(
                  width: 24,
                  height: 60,
                  child: Center(child: VectorIcon(WmIcon.dots, size: 15, color: wm.pale)),
                ),
              ),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: look.color.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(look.icon, size: 21, color: look.color),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(goal.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: wmText(16, wm.ink)),
                      const SizedBox(height: 1),
                      Row(
                        children: [
                          Icon(
                            goal.repeatsDaily ? Icons.repeat_rounded : Icons.flag_rounded,
                            size: 12,
                            color: wm.pale,
                          ),
                          const SizedBox(width: 3),
                          Text(goal.repeatsDaily ? 'Every day' : 'Once', style: wmText(12, wm.pale)),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.fromLTRB(6, 1, 5, 1),
                            decoration: BoxDecoration(color: wm.foam, borderRadius: BorderRadius.circular(8)),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text('+$dropsPerGoal', style: wmText(11, dropColor, bold: true)),
                                const SizedBox(width: 2),
                                VectorIcon(WmIcon.drop, size: 10, color: dropColor),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Semantics(
                button: true,
                label: 'Mark "${goal.title}" done',
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _tick,
                  child: SizedBox(
                    width: 54,
                    height: 60,
                    child: Center(
                      child: AnimatedBuilder(
                        animation: _done,
                        builder: (context, _) {
                          final u = _done.value;
                          final pop = math.sin(math.min(1, u / 0.45) * math.pi) * 0.25;
                          final fill = math.min(1.0, u * 3);
                          return CustomPaint(
                            painter: _Burst(u, look.color),
                            child: Transform.scale(
                              scale: 1 + pop,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Color.lerp(wm.foam, wm.deep, fill),
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Color.lerp(wm.pale, wm.deep, fill)!, width: 2.2),
                                ),
                                alignment: Alignment.center,
                                child: VectorIcon(
                                  WmIcon.tick,
                                  size: 11,
                                  color: Color.lerp(wm.pale, Colors.white, fill)!,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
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

/// Little sparkles flying out of the tick.
class _Burst extends CustomPainter {
  _Burst(this.u, this.color);

  final double u;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (u <= 0 || u >= 0.8) return;
    final v = u / 0.8;
    final c = size.center(Offset.zero);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 + 0.3;
      final d = 10 + 18 * Curves.easeOut.transform(v);
      sparkle(canvas, c + Offset(math.cos(a), math.sin(a)) * d, 4.5 * (1 - v), color.withValues(alpha: 1 - v));
    }
  }

  @override
  bool shouldRepaint(_Burst old) => old.u != u || old.color != color;
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.onCalendar,
    required this.onMarket,
    required this.onAdd,
    required this.onCare,
    required this.onProfile,
  });

  final VoidCallback onCalendar;
  final VoidCallback onMarket;
  final VoidCallback onAdd;
  final VoidCallback onCare;
  final VoidCallback onProfile;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    Widget item(String label, Widget icon, VoidCallback onTap, {String? semantics}) => Expanded(
      child: Semantics(
        button: true,
        label: semantics ?? label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          child: SizedBox(
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(height: 26, child: Center(child: icon)),
                const SizedBox(height: 3),
                Text(label, style: wmText(11, Colors.white.withValues(alpha: 0.9))),
              ],
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: 76,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [wm.bar, wm.deep],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1),
              boxShadow: [
                BoxShadow(color: wm.deep.withValues(alpha: 0.25), blurRadius: 16, offset: const Offset(0, 6)),
              ],
            ),
            child: Row(
              children: [
                item('Calendar', const VectorIcon(WmIcon.calendar, size: 24, color: Colors.white), onCalendar),
                item('Market', const VectorIcon(WmIcon.shop, size: 24, color: Colors.white), onMarket),
                const SizedBox(width: 70),
                item(
                  'Care',
                  const VectorIcon(WmIcon.care, size: 24, color: Colors.white),
                  onCare,
                  semantics: 'Care for your axolotl',
                ),
                item(
                  'Me',
                  const VectorIcon(WmIcon.dashboard, size: 24, color: Colors.white),
                  onProfile,
                  semantics: 'Your profile',
                ),
              ],
            ),
          ),
          // The add button sits up out of the bar.
          Positioned(
            top: 0,
            child: Semantics(
              button: true,
              label: 'Add a goal',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onAdd,
                child: Container(
                  width: 62,
                  height: 62,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color.lerp(wm.base, Colors.white, 0.45)!, wm.bar],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(color: wm.deep.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Container(
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: VectorIcon(WmIcon.plus, size: 22, color: wm.deep),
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

/// Clips to the last [width] of the box, where the progress fill is.
class _FromRight extends CustomClipper<Rect> {
  const _FromRight(this.width);

  final double width;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(size.width - width, 0, size.width, size.height);

  @override
  bool shouldReclip(_FromRight old) => old.width != width;
}
