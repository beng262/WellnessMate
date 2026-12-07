import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/axo/axo_morph.dart';
import '../../core/axo/axo_outfit.dart';
import '../../core/axo/living_axo.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../auth/auth_repository.dart';
import '../profile/profile_repository.dart';
import 'care.dart';
import '../../core/theme/comfort_settings.dart';

/// One slow minute of breathing with the axolotl: in for four, out for six,
/// six times. A longer breath out is the calming part.
class BreatheScreen extends ConsumerStatefulWidget {
  const BreatheScreen({super.key});

  static const breathIn = 4.0;
  static const breathOut = 6.0;
  static const rounds = 6;

  @override
  ConsumerState<BreatheScreen> createState() => _BreatheScreenState();
}

class _BreatheScreenState extends ConsumerState<BreatheScreen> with SingleTickerProviderStateMixin {
  static const _cycle = BreatheScreen.breathIn + BreatheScreen.breathOut;
  late final _clock = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (_cycle * BreatheScreen.rounds * 1000).round()),
  );
  bool _inhaling = true;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _clock.addListener(_onTick);
    _clock.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
    _clock.forward();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  double get _seconds => _clock.value * _cycle * BreatheScreen.rounds;

  void _onTick() {
    final inhaling = (_seconds % _cycle) < BreatheScreen.breathIn;
    if (inhaling != _inhaling) {
      Buzz.select();
      setState(() => _inhaling = inhaling);
    }
  }

  void _finish() {
    if (_done) return;
    setState(() => _done = true);
    Buzz.light();
    final uid = ref.read(currentUidProvider);
    if (uid != null) {
      ref
          .read(profileRepositoryProvider)
          .care(uid, Need.play)
          .catchError((Object e, StackTrace s) => reportError(null, e, s));
    }
  }

  /// 0 (breathed out) to 1 (breathed in), eased.
  double get _fullness {
    final t = _seconds % _cycle;
    if (t < BreatheScreen.breathIn) return Curves.easeInOut.transform(t / BreatheScreen.breathIn);
    return 1 - Curves.easeInOut.transform((t - BreatheScreen.breathIn) / BreatheScreen.breathOut);
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final profile = ref.watch(profileProvider).value;
    final petName = profile?.petName ?? 'Axo';
    final still = MediaQuery.disableAnimationsOf(context);
    final round = math.min(BreatheScreen.rounds, (_seconds / _cycle).floor() + 1);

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
              Text('Breathe with $petName', style: wmTitle(26, Colors.white)),
              const SizedBox(height: 6),
              Text(
                _done ? 'Lovely. You gave yourself a minute.' : 'Breathe in for 4, out for 6',
                style: wmText(15, Colors.white.withValues(alpha: 0.9)),
              ),
              Expanded(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (context, _) {
                      final f = still || _done ? 0.6 : _fullness;
                      final ring = 190 + 90 * f;
                      return SizedBox.square(
                        dimension: 300,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: ring,
                              height: ring,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white.withValues(alpha: 0.18 + 0.12 * f),
                                border: Border.all(color: Colors.white.withValues(alpha: 0.7), width: 3),
                              ),
                            ),
                            Transform.scale(
                              scale: 0.95 + 0.1 * f,
                              child: LivingAxo(
                                morph: profile?.morph ?? AxoMorph.mist,
                                outfit: profile?.outfit ?? AxoOutfit.none,
                                height: 170,
                                bubbles: false,
                                idle: false,
                                semanticLabel: '$petName breathing with you',
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  _done ? 'All done' : (_inhaling ? 'Breathe in...' : 'Breathe out...'),
                  style: wmTitle(28, Colors.white),
                ),
              ),
              const SizedBox(height: 8),
              if (!_done)
                Text('$round of ${BreatheScreen.rounds}', style: wmText(15, Colors.white.withValues(alpha: 0.85)))
              else
                const SizedBox(height: 20),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: () => context.pop(),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: wm.deep,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
                      textStyle: wmTitle(18, wm.deep),
                    ),
                    child: Text(_done ? 'Done' : 'Stop for now'),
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
