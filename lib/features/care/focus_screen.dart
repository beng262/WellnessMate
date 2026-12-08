import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/providers.dart';
import '../../core/theme/comfort_settings.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../goals/goal.dart';
import '../goals/goal_logic.dart';
import '../goals/goal_repository.dart';
import '../profile/profile_repository.dart';

/// A focus timer: pick one thing and how long, then the axolotl sits with
/// you while a ring slowly empties. No sounds and no ticking seconds, only
/// the minutes left, and a heads-up a minute before the end so it never
/// comes as a surprise. Helps with time blindness and with starting.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key, this.goalId});

  /// The goal to work on, if one was picked from the list.
  final String? goalId;

  static const lengths = [5, 10, 15, 25];

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

enum _Stage { setup, running, finished }

class _FocusScreenState extends ConsumerState<FocusScreen> {
  late String? _goalId = widget.goalId;
  int _minutes = 10;
  _Stage _stage = _Stage.setup;

  /// When it ends, while running; null while paused.
  DateTime? _end;

  /// What was left when paused.
  Duration _left = Duration.zero;
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Duration get _remaining {
    final end = _end;
    if (end == null) return _left;
    final left = end.difference(DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  bool get _paused => _stage == _Stage.running && _end == null;

  void _start() {
    Buzz.select();
    _left = Duration(minutes: _minutes);
    _resume();
  }

  void _resume() {
    _end = DateTime.now().add(_left);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_remaining == Duration.zero) {
        _finish();
      } else {
        setState(() {});
      }
    });
    setState(() => _stage = _Stage.running);
  }

  void _pause() {
    _left = _remaining;
    _end = null;
    _tick?.cancel();
    setState(() {});
  }

  void _finish() {
    _tick?.cancel();
    _end = null;
    Buzz.light();
    setState(() => _stage = _Stage.finished);
  }

  void _reset() {
    _tick?.cancel();
    _end = null;
    setState(() => _stage = _Stage.setup);
  }

  void _markDone(DayGoal item) {
    Buzz.light();
    final day = ref.read(todayProvider);
    final earned = earnedFor(item.goal.title, ref.read(dayRecordProvider(day)).value?.paid(except: item.goal.id) ?? 0);
    ref
        .read(goalRepositoryProvider)
        .setDone(item.goal, day: day, done: true, drops: earned)
        .catchError((Object e, StackTrace s) => reportError(mounted ? context : null, e, s));
    showMessage(
      context,
      earned > 0 ? '"${item.goal.title}" is done. +$earned drops' : '"${item.goal.title}" is done. Lovely work.',
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final petName = profile?.petName ?? 'Axo';
    final open = switch (ref.watch(todayGoalsProvider)) {
      AsyncData(:final value) => value.where((g) => !g.done).toList(),
      _ => const <DayGoal>[],
    };
    final goal = open.where((g) => g.goal.id == _goalId).firstOrNull;
    final axo = LivingAxo(
      morph: profile?.morph ?? AxoMorph.mist,
      outfit: profile?.outfit ?? AxoOutfit.none,
      height: _stage == _Stage.setup ? 120 : 150,
      bubbles: false,
      idle: false,
      sleepy: _paused,
      semanticLabel: '$petName, focusing with you',
    );

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [wm.track, wm.sky], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  IconTap(
                    icon: Icons.close_rounded,
                    label: 'Close',
                    color: Colors.white,
                    onPressed: () => context.pop(),
                  ),
                  const Spacer(),
                ],
              ),
              Text('Focus with $petName', style: wmTitle(26, Colors.white)),
              const SizedBox(height: 6),
              Expanded(
                child: switch (_stage) {
                  _Stage.setup => _setup(wm, open, petName, axo),
                  _Stage.running => _running(wm, goal, axo),
                  _Stage.finished => _finished(wm, goal),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _setup(WmPalette wm, List<DayGoal> open, String petName, Widget axo) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      children: [
        Text(
          'Pick one thing. $petName will sit with you, quietly.',
          textAlign: TextAlign.center,
          style: wmText(15, Colors.white.withValues(alpha: 0.92)),
        ),
        const SizedBox(height: 12),
        Center(child: axo),
        const SizedBox(height: 12),
        _Section(
          title: 'Working on',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in open)
                _Choice(
                  label: g.goal.title,
                  selected: _goalId == g.goal.id,
                  onTap: () => setState(() => _goalId = g.goal.id),
                ),
              _Choice(
                label: 'Something else',
                selected: _goalId == null || open.every((g) => g.goal.id != _goalId),
                onTap: () => setState(() => _goalId = null),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Section(
          title: 'For',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in FocusScreen.lengths)
                _Choice(label: '$m minutes', selected: _minutes == m, onTap: () => setState(() => _minutes = m)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _WhiteButton(label: 'Start $_minutes minutes', onPressed: _start),
      ],
    );
  }

  Widget _running(WmPalette wm, DayGoal? goal, Widget axo) {
    final left = _remaining;
    final total = Duration(minutes: _minutes);
    final fraction = total.inSeconds == 0 ? 0.0 : left.inSeconds / total.inSeconds;
    final minutes = (left.inSeconds / 60).ceil();
    final nearlyDone = left <= const Duration(minutes: 1);
    final status = nearlyDone ? 'Less than a minute' : '$minutes minutes left';
    return Column(
      children: [
        Text(
          goal?.goal.title ?? 'Focusing',
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: wmText(16, Colors.white.withValues(alpha: 0.92), bold: true),
        ),
        Expanded(
          child: Center(
            child: SizedBox.square(
              dimension: 280,
              child: CustomPaint(
                painter: _Ring(fraction: fraction, track: Colors.white.withValues(alpha: 0.25), fill: Colors.white),
                child: Center(child: axo),
              ),
            ),
          ),
        ),
        // Read out once a minute, not every second.
        Semantics(liveRegion: true, child: Text(_paused ? 'Paused' : status, style: wmTitle(28, Colors.white))),
        const SizedBox(height: 6),
        SizedBox(
          height: 22,
          child: nearlyDone && !_paused
              ? Text(
                  'Nearly there. A good moment to wind down.',
                  style: wmText(15, Colors.white.withValues(alpha: 0.92)),
                )
              : null,
        ),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Row(
            children: [
              Expanded(
                child: _OutlineButton(label: 'Stop', onPressed: _reset),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _WhiteButton(label: _paused ? 'Carry on' : 'Pause', onPressed: _paused ? _resume : _pause),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _finished(WmPalette wm, DayGoal? goal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        children: [
          const Spacer(),
          const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 44),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              'You focused for $_minutes minutes',
              textAlign: TextAlign.center,
              style: wmTitle(26, Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Have a stretch and a sip of water before the next thing.',
            textAlign: TextAlign.center,
            style: wmText(15, Colors.white.withValues(alpha: 0.92)),
          ),
          const Spacer(),
          if (goal != null) ...[
            _WhiteButton(label: 'Mark "${goal.goal.title}" done', onPressed: () => _markDone(goal)),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: _OutlineButton(label: 'Another round', onPressed: _reset),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _OutlineButton(label: 'Finish', onPressed: () => context.pop()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: wmTitle(17, wm.deep))),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? wm.deep : wm.foam,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: wmText(15, selected ? Colors.white : wm.deep, bold: selected),
          ),
        ),
      ),
    );
  }
}

class _WhiteButton extends StatelessWidget {
  const _WhiteButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: wm.deep,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          textStyle: wmTitle(17, wm.deep),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class _OutlineButton extends StatelessWidget {
  const _OutlineButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: const BorderSide(color: Colors.white, width: 2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          textStyle: wmTitle(17, Colors.white),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// What's left, as a ring that empties clockwise from the top.
class _Ring extends CustomPainter {
  _Ring({required this.fraction, required this.track, required this.fill});

  final double fraction;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 14.0;
    final rect = (Offset.zero & size).deflate(width / 2);
    canvas.drawOval(
      rect,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
    if (fraction <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * fraction.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = fill
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.fraction != fraction || old.track != track || old.fill != fill;
}
