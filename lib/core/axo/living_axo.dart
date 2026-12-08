import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'axo_geometry.dart';
import 'axo_morph.dart';
import 'axo_outfit.dart';
import 'axo_painter.dart';

/// The axolotl, alive. It breathes, blinks, looks around and ripples its
/// gills; every so often it waves, stretches, wiggles or glances about on
/// its own. Tap it for a squish and a smile; tap it a few times quickly and
/// it giggles. [LivingAxoState.celebrate] is a happy hop for a finished goal
/// and [LivingAxoState.talk] moves its mouth while it says something.
///
/// Drawn in one piece by [paintAxo], so nothing can flicker or come apart.
/// Holds still when the system asks for reduced motion, but still smiles
/// when tapped.
class LivingAxo extends StatefulWidget {
  const LivingAxo({
    super.key,
    required this.morph,
    this.outfit = AxoOutfit.none,
    this.height = 140,
    this.semanticLabel,
    this.onTap,
    this.bubbles = true,
    this.sleepy = false,
    this.excited = false,
    this.floating = false,
    this.idle = true,
    this.shadow,
    this.growth = 1,
    this.onPet,
    this.swimming = false,
    this.swimDirection = 1,
    this.swimAmount = 1,
  });

  final AxoMorph morph;
  final AxoOutfit outfit;
  final double height;
  final String? semanticLabel;
  final VoidCallback? onTap;

  /// Blows a small bubble now and then.
  final bool bubbles;

  /// Heavy eyelids, slow breathing, the odd nod and yawn. For late at night.
  final bool sleepy;

  /// Everything's done today: perkier gills and happy hops.
  final bool excited;

  /// Drifts up and down as if swimming, instead of standing.
  final bool floating;

  /// Waves, stretches and wiggles on its own now and then.
  final bool idle;

  /// A soft shadow under its feet, in this colour.
  final Color? shadow;

  /// How grown up it is, from 0, a newborn, to 1, grown (see [paintAxo]).
  final double growth;

  /// Called every so often while it's being stroked.
  final VoidCallback? onPet;

  /// Swimming along, on its way somewhere: leaning into the water towards
  /// [swimDirection] (1 is right, -1 left) and paddling.
  final bool swimming;
  final double swimDirection;

  /// How far into its stroke it is, from 0, standing, to 1, swimming flat
  /// out: eased in and out so it joins up with the one standing or resting
  /// at either end of the way.
  final double swimAmount;

  static const aspectRatio = AxoGeometry.width / AxoGeometry.height;

  /// How far the middle of the head is from the left of an axolotl drawn
  /// [height] tall. Place it by this, not by half its width, so the head
  /// lines up with what's above or below it rather than the gills and tail.
  static double headX(double height) => (AxoGeometry.headCentre.dx - AxoGeometry.left) * height / AxoGeometry.height;

  @override
  State<LivingAxo> createState() => LivingAxoState();
}

enum _Act { wave, wiggle, stretch, lookAround, hop, celebrate, giggle, nod, yawn, eat, bathe, play, swim }

class LivingAxoState extends State<LivingAxo> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _frame = _Frame();
  final _rng = math.Random();
  bool _still = false;
  Timer? _stillSmile;

  double _t = 0;
  double _lastT = 0;

  /// The time the ticker last started at.
  double _resumeAt = 0;

  // Blinking.
  double _nextBlink = 1.2;
  double _blinkStart = -10;

  // Looking about and tilting.
  Offset _gaze = Offset.zero;
  Offset _gazeTarget = Offset.zero;
  double _nextGaze = 2;
  double _tilt = 0;
  double _tiltTarget = 0;
  double _nextTilt = 3.5;

  // Gills and tail run on their own phases so speed changes stay smooth.
  double _gillPhase = 0;
  double _gillSwing = 0.06;
  double _tailPhase = 0;
  double _tailSwing = 0.07;

  // The current action, and the next time one may start on its own.
  _Act? _act;
  double _actStart = 0;
  double _actLength = 0;
  double _nextAct = 6;

  // Taps.
  double _squishStart = -10;
  double _smileUntil = -10;
  double _talkUntil = -10;
  final _taps = <double>[];

  double _nextBubble = 3;
  double _nextNote = 4;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      if (_ticker.isActive) _ticker.stop();
      _frame.reset();
    } else if (!_ticker.isActive) {
      // A ticker counts from nothing each time it starts; the axolotl's
      // own clock carries on, or it would wait for the old times to come
      // round again before it blinked or moved.
      _resumeAt = _t;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _stillSmile?.cancel();
    _frame.dispose();
    super.dispose();
  }

  // ---- Things the screen can ask for ----

  /// A big happy hop with arms up, hearts and sparkles. For a finished goal.
  void celebrate() {
    if (_still) return _smileForAMoment(1.4);
    _start(_Act.celebrate, 1.5);
    _smileUntil = _t + 1.6;
    _gazeTarget = Offset.zero;
    _tiltTarget = 0;
    for (var i = 0; i < 5; i++) {
      _frame.particles.add(_Particle.heart(_t + i * 0.1, 172 + (_rng.nextDouble() - 0.5) * 150, 100, _rng));
    }
    for (var i = 0; i < 6; i++) {
      _frame.particles.add(
        _Particle.sparkle(_t + i * 0.06, 172 + (_rng.nextDouble() - 0.5) * 260, 120 + _rng.nextDouble() * 200, _rng),
      );
    }
  }

  /// A little swim: it pushes off the floor, paddles a lazy loop through
  /// the water and settles back where it was.
  void swim() {
    if (_still) return;
    _start(_Act.swim, 4.6);
  }

  /// A happy hop in a shower of hearts: love, for a goal past the ones that
  /// earn drops.
  void love() {
    if (_still) return _smileForAMoment(1.4);
    _start(_Act.celebrate, 1.5);
    _smileUntil = _t + 1.8;
    _gazeTarget = Offset.zero;
    _tiltTarget = 0;
    for (var i = 0; i < 10; i++) {
      _frame.particles.add(_Particle.heart(_t + i * 0.09, 172 + (_rng.nextDouble() - 0.5) * 190, 100, _rng));
    }
  }

  /// A squish and a smile, looking towards [at] (a point on the widget).
  void boop([Offset? at]) {
    if (_still) return _smileForAMoment(1);
    _squishStart = _t;
    _smileUntil = math.max(_smileUntil, _t + 0.9);
    if (at != null) {
      final s = widget.height / AxoGeometry.height;
      final v = Offset(at.dx / s + AxoGeometry.left - 171.6, at.dy / s + AxoGeometry.top - 154.5);
      if (v.distance > 1) _gazeTarget = v / v.distance * 6;
      _tiltTarget = (v.dx.sign * 0.09);
      _nextGaze = _t + 2.5;
      _nextTilt = _t + 2.5;
    }
    _frame.particles.add(_Particle.heart(_t, 172 + (_rng.nextDouble() - 0.5) * 70, 92, _rng));
    _taps
      ..add(_t)
      ..removeWhere((tap) => _t - tap > 1.6);
    if (_taps.length >= 3 && _act != _Act.giggle) {
      _taps.clear();
      _start(_Act.giggle, 1.4);
      _smileUntil = _t + 1.5;
      for (var i = 0; i < 3; i++) {
        _frame.particles.add(_Particle.heart(_t + 0.1 + i * 0.12, 172 + (_rng.nextDouble() - 0.5) * 120, 96, _rng));
      }
    }
  }

  // Stroking.
  Offset? _lastStroke;
  double _stroked = 0;

  /// Stroked with a finger at [at] (a point on the widget): it leans into
  /// it with its eyes shut happily, and a heart floats up every so often.
  void pet(Offset at) {
    if (_still) return _smileForAMoment(1);
    final last = _lastStroke;
    _lastStroke = at;
    if (last == null) return;
    _stroked += (at - last).distance;
    _smileUntil = math.max(_smileUntil, _t + 0.8);
    final s = widget.height / AxoGeometry.height;
    _tiltTarget = ((at.dx / s + AxoGeometry.left - 171.6) / 500).clamp(-0.12, 0.12);
    _nextTilt = _t + 2;
    if (_stroked > 40) {
      _stroked = 0;
      _frame.particles.add(_Particle.heart(_t, at.dx / s + AxoGeometry.left, at.dy / s + AxoGeometry.top - 30, _rng));
      widget.onPet?.call();
    }
  }

  void _petDone() {
    _lastStroke = null;
    _stroked = 0;
  }

  /// Moves the mouth for about [seconds], as if speaking.
  void talk(double seconds) {
    if (_still) return;
    _talkUntil = _t + seconds;
  }

  /// A friendly wave.
  void wave() {
    if (_still) return;
    _start(_Act.wave, 1.9);
  }

  /// A snack drops in and gets happily munched.
  void eat() {
    if (_still) return _smileForAMoment(1.2);
    _start(_Act.eat, 1.8);
    _smileUntil = -10;
    _gazeTarget = const Offset(0, -6);
    _frame.particles.add(_Particle.food(_t, 172, 20, _rng));
    for (var i = 0; i < 3; i++) {
      _frame.particles.add(_Particle.heart(_t + 1.2 + i * 0.12, 172 + (_rng.nextDouble() - 0.5) * 120, 100, _rng));
    }
  }

  /// A fizzy bubble bath.
  void bathe() {
    if (_still) return _smileForAMoment(1.2);
    _start(_Act.bathe, 1.9);
    _smileUntil = _t + 1.9;
    for (var i = 0; i < 14; i++) {
      _frame.particles.add(
        _Particle.bubble(_t + i * 0.07, 90 + _rng.nextDouble() * 170, 300 + _rng.nextDouble() * 120, _rng),
      );
    }
    for (var i = 0; i < 4; i++) {
      _frame.particles.add(
        _Particle.sparkle(
          _t + 0.5 + i * 0.15,
          172 + (_rng.nextDouble() - 0.5) * 240,
          150 + _rng.nextDouble() * 200,
          _rng,
        ),
      );
    }
  }

  /// Two bouncy hops, arms up.
  void play() {
    if (_still) return _smileForAMoment(1.2);
    _start(_Act.play, 1.5);
    _smileUntil = _t + 1.5;
    for (var i = 0; i < 6; i++) {
      _frame.particles.add(
        _Particle.sparkle(_t + i * 0.12, 172 + (_rng.nextDouble() - 0.5) * 280, 120 + _rng.nextDouble() * 220, _rng),
      );
    }
  }

  void _smileForAMoment(double seconds) {
    _frame.pose.happyEyes = true;
    _frame.ping();
    _stillSmile?.cancel();
    _stillSmile = Timer(Duration(milliseconds: (seconds * 1000).round()), () {
      _frame.pose.happyEyes = false;
      _frame.ping();
    });
  }

  void _start(_Act act, double length) {
    _act = act;
    _actStart = _t;
    _actLength = length;
  }

  // ---- The frame loop ----

  void _tick(Duration elapsed) {
    final t = _resumeAt + elapsed.inMicroseconds / 1e6;
    final dt = (t - _lastT).clamp(0.0, 0.1);
    _lastT = t;
    _t = t;
    final sleepy = widget.sleepy;

    if (_act != null && t - _actStart > _actLength) _act = null;
    final u = _act == null ? 0.0 : ((t - _actStart) / _actLength).clamp(0.0, 1.0);
    final env = _act == null ? 0.0 : _envelope(u);

    // Something to do while nothing's going on.
    if (_act == null && widget.idle && t >= _nextAct) {
      final (act, length) = _pickIdle();
      _start(act, length);
      _nextAct = t + _actLength + (sleepy ? 7 : 5) + _rng.nextDouble() * 7;
    }

    // Blinks, sometimes doubled.
    if (t >= _nextBlink) {
      _blinkStart = t;
      _nextBlink = t + (_rng.nextDouble() < 0.22 ? 0.3 : 2.0 + _rng.nextDouble() * 3.8);
    }
    if (t >= _nextGaze && _act != _Act.lookAround) {
      _gazeTarget = _rng.nextDouble() < 0.4
          ? Offset.zero
          : Offset((_rng.nextDouble() - 0.5) * 12, (_rng.nextDouble() - 0.5) * 7);
      _nextGaze = t + 1.8 + _rng.nextDouble() * 3.5;
    }
    if (t >= _nextTilt) {
      _tiltTarget = _rng.nextDouble() < 0.5 ? 0 : (_rng.nextDouble() - 0.5) * 0.15;
      _nextTilt = t + 3 + _rng.nextDouble() * 5;
    }
    if (_act == _Act.swim) {
      _gazeTarget = Offset(6 * math.cos(2 * math.pi * u), -2);
    } else if (widget.swimming) {
      _gazeTarget = Offset(7 * widget.swimDirection, -1);
    }
    if (_act == _Act.lookAround) {
      _gazeTarget = Offset(u < 0.45 ? -7 : (u < 0.85 ? 7 : 0), -1);
      _tiltTarget = u < 0.45 ? -0.07 : (u < 0.85 ? 0.07 : 0);
    }

    final happy = t < _smileUntil || _act == _Act.wiggle || _act == _Act.giggle;
    final swimming = widget.swimming || _act == _Act.swim;
    final fast = happy || swimming || _act == _Act.celebrate || _act == _Act.play || _act == _Act.bathe;

    // Gills ripple; quicker and wider when happy.
    final gillTarget = (fast ? 0.2 : (widget.excited ? 0.09 : 0.065)) * (sleepy ? 0.6 : 1);
    _gillSwing += (gillTarget - _gillSwing) * (1 - math.exp(-dt * 6));
    _gillPhase += dt * 2 * math.pi / (fast ? 0.42 : (sleepy ? 3.2 : 2.1));
    final tailTarget = fast ? 0.16 : 0.07;
    _tailSwing += (tailTarget - _tailSwing) * (1 - math.exp(-dt * 5));
    _tailPhase += dt * 2 * math.pi / (fast ? 0.5 : 2.9);

    final ease = 1 - math.exp(-dt * 6);
    _gaze += (_gazeTarget - _gaze) * ease;
    _tilt += (_tiltTarget - _tilt) * ease;

    // Bubbles, and music notes when it's wearing headphones.
    if (widget.bubbles && t >= _nextBubble) {
      // From the corner of the mouth, out past the cheek, then up.
      _frame.particles.add(_Particle.bubble(t, 204, 206, _rng));
      if (_rng.nextDouble() < 0.4) {
        _frame.particles.add(_Particle.bubble(t + 0.35, 204, 206, _rng));
      }
      // A trail of them while swimming.
      _nextBubble = t + (swimming ? 0.5 + _rng.nextDouble() * 0.6 : 3.5 + _rng.nextDouble() * 5);
    }
    if (widget.outfit.wears(Accessory.headphones) && t >= _nextNote && !sleepy) {
      _frame.particles.add(_Particle.note(t, _rng.nextBool() ? 70 : 270, 120, _rng));
      _nextNote = t + 1.4 + _rng.nextDouble() * 2.2;
    }
    if (sleepy && _act == _Act.nod && u > 0.3 && !_frame.particles.any((p) => p.kind == _Kind.zed && t - p.start < 1)) {
      _frame.particles.add(_Particle.zed(t, 250, 90, _rng));
    }
    _frame.particles.removeWhere((p) => t > p.start + p.life);

    _pose(t, u, env, happy);
    _frame.ping();
  }

  (_Act, double) _pickIdle() {
    if (widget.sleepy) return _rng.nextBool() ? (_Act.nod, 3.2) : (_Act.yawn, 2.4);
    final r = _rng.nextDouble();
    if (widget.excited && r < 0.3) return (_Act.hop, 0.7);
    // Now and then, a little swim.
    if (!widget.floating && _rng.nextDouble() < 0.14) return (_Act.swim, 4.6);
    if (r < 0.32) return (_Act.lookAround, 2.6);
    if (r < 0.52) return (_Act.wave, 1.9);
    if (r < 0.72) return (_Act.wiggle, 1.5);
    if (r < 0.88) return (_Act.stretch, 2.2);
    return (_Act.hop, 0.7);
  }

  void _pose(double t, double u, double env, bool happy) {
    final p = _frame.pose;
    final h = AxoGeometry.height;
    final sleepy = widget.sleepy;
    p.time = t;
    p.breath = math.sin(2 * math.pi * t / (sleepy ? 4.8 : 3.4));
    p.gaze = _gaze;
    p.tilt = _tilt;
    p.headDrop = 0;
    p.gillPhase = _gillPhase;
    p.gillSwing = _gillSwing;
    p.tail = _tailSwing * math.sin(_tailPhase);
    p.armLeft = 0.03 * p.breath;
    p.armRight = 0.03 * p.breath;
    p.squashX = 1;
    p.squashY = 1;
    p.lean = 0;
    p.drift = 0;
    p.rise = widget.floating ? (0.02 * h) * (1 + math.sin(2 * math.pi * t / 4.2)) : 0;
    p.mouthX = 1;
    p.mouthY = sleepy ? 0.55 : 1;
    p.happyEyes = happy;

    // Eyelids: blinks on top of how open the eyes rest.
    final b = (t - _blinkStart) / 0.17;
    final blink = b >= 0 && b <= 1 ? math.sin(math.pi * b) : 0.0;
    var lids = sleepy ? 0.5 : 0.0;

    switch (_act) {
      case _Act.wave:
        // The arm comes out to the side, clear of the cheek, and swings
        // gently; the head leans away to make room.
        p.armRight += 0.7 * env + 0.2 * env * math.sin(u * 2 * math.pi * 2.5);
        p.tilt -= 0.05 * env;
        p.lean -= 0.02 * env;
        p.mouthY *= 1 + 0.15 * env;
      case _Act.wiggle:
      case _Act.giggle:
        p.lean = 0.1 * env * math.sin(u * 2 * math.pi * (_act == _Act.giggle ? 3.5 : 2.5));
        p.armLeft += 0.3 * env;
        p.armRight += 0.3 * env;
      case _Act.stretch:
        p.armLeft += 0.8 * env;
        p.armRight += 0.8 * env;
        p.squashY = 1 + 0.05 * env;
        p.squashX = 1 - 0.03 * env;
        lids = math.max(lids, env);
        p.mouthY = 1 + 0.7 * env;
        p.mouthX = 1 - 0.1 * env;
      case _Act.hop:
        _hop(p, u, 0.06 * h);
        p.happyEyes = true;
      case _Act.celebrate:
        _hop(p, u, 0.15 * h);
        p.armLeft += 0.9 * env + 0.2 * env * math.sin(u * 2 * math.pi * 4);
        p.armRight += 0.9 * env + 0.2 * env * math.sin(u * 2 * math.pi * 4 + 1);
        p.happyEyes = true;
        p.mouthX = 1.1;
        p.mouthY = 1.25;
      case _Act.nod:
        // Head droops, then snaps back up.
        final droop = u < 0.75
            ? Curves.easeIn.transform(u / 0.75)
            : 1 - Curves.easeOutBack.transform((u - 0.75) / 0.25);
        p.headDrop = 7 * droop;
        p.tilt += 0.08 * droop;
        lids = 0.5 + 0.5 * droop;
      case _Act.yawn:
        lids = math.max(lids, env);
        p.mouthY = 0.55 + 1.3 * env;
        p.mouthX = 1 - 0.15 * env;
        p.armLeft += 0.35 * env;
        p.armRight += 0.35 * env;
      case _Act.eat:
        // Waits for the snack to fall in, then munches.
        if (u > 0.28) {
          final chew = math.sin((u - 0.28) / 0.72 * math.pi * 5).abs();
          p.mouthY = 0.35 + 0.9 * chew;
          p.mouthX = 0.9 + 0.15 * chew;
          p.happyEyes = u > 0.4;
          p.tilt += 0.05 * math.sin(u * math.pi * 6);
        } else {
          p.mouthY = 1.3;
        }
      case _Act.bathe:
        p.lean = 0.08 * env * math.sin(u * 2 * math.pi * 3);
        p.squashY *= 1 + 0.03 * math.sin(u * 2 * math.pi * 6) * env;
        p.happyEyes = true;
      case _Act.play:
        _hop(p, u < 0.5 ? u * 2 : (u - 0.5) * 2, 0.09 * h);
        p.armLeft += 0.8 * env;
        p.armRight += 0.8 * env;
        p.happyEyes = true;
        p.mouthY = 1.2;
      case _Act.swim:
        // Up off the floor and round a lazy loop, leaning the way it's
        // going, then back down to land where it started.
        final lift = math.sin(math.pi * u);
        p.rise += 0.3 * h * lift + 0.015 * h * lift * math.sin(t * 3);
        p.drift = 0.12 * AxoGeometry.width * math.sin(2 * math.pi * u) * env;
        p.lean += 0.16 * math.cos(2 * math.pi * u) * env;
        _paddle(p, t, env);
        p.mouthY = 0.85;
      case _Act.lookAround:
      case null:
        break;
    }

    if (widget.swimming) {
      final a = widget.swimAmount.clamp(0.0, 1.0);
      p.rise += 0.02 * h * math.sin(t * 3.2) * a;
      p.lean += 0.2 * widget.swimDirection * a;
      _paddle(p, t, a);
      if (a > 0.5) p.mouthY = 0.85;
    }

    // A tap squishes it down and lets it spring back.
    final sq = t - _squishStart;
    if (sq >= 0 && sq < 0.5) {
      final w = math.sin(math.pi * sq / 0.5) * math.exp(-sq * 3);
      p.squashY *= 1 - 0.1 * w;
      p.squashX *= 1 + 0.07 * w;
    }

    // Talking: the mouth bobs open and shut, a bit irregularly.
    if (t < _talkUntil && !p.happyEyes) {
      final chatter = 0.5 + 0.5 * math.sin(t * 17) * math.sin(t * 5.3 + 1);
      p.mouthY *= 0.6 + 0.6 * chatter;
    } else if (t < _talkUntil) {
      p.mouthY *= 0.9 + 0.25 * (0.5 + 0.5 * math.sin(t * 15));
    }

    p.lids = p.happyEyes ? 0 : math.max(lids, blink);
  }

  /// Arms paddling in turn, as it swims.
  void _paddle(AxoPose p, double t, double amount) {
    p.armLeft += amount * (0.45 + 0.4 * math.sin(t * 8));
    p.armRight += amount * (0.45 + 0.4 * math.sin(t * 8 + math.pi));
  }

  /// Crouch, jump, land with a squash.
  void _hop(AxoPose p, double u, double height) {
    if (u < 0.15) {
      final c = math.sin(math.pi * u / 0.15);
      p.squashY *= 1 - 0.07 * c;
      p.squashX *= 1 + 0.05 * c;
    } else if (u < 0.8) {
      final v = (u - 0.15) / 0.65;
      p.rise += height * math.sin(math.pi * v);
      p.squashY *= 1 + 0.05 * math.sin(math.pi * v);
      p.squashX *= 1 - 0.03 * math.sin(math.pi * v);
    } else {
      final c = math.sin(math.pi * (u - 0.8) / 0.2);
      p.squashY *= 1 - 0.08 * c;
      p.squashX *= 1 + 0.06 * c;
    }
  }

  /// Eases in over the first fifth and out over the last quarter.
  static double _envelope(double u) {
    if (u < 0.2) return Curves.easeOut.transform(u / 0.2);
    if (u > 0.75) return Curves.easeInOut.transform((1 - u) / 0.25);
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final w = h * LivingAxo.aspectRatio;
    return Semantics(
      label: widget.semanticLabel,
      button: widget.onTap != null,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => boop(d.localPosition),
        onTap: widget.onTap,
        onPanStart: (d) => _lastStroke = d.localPosition,
        onPanUpdate: (d) => pet(d.localPosition),
        onPanEnd: (_) => _petDone(),
        onPanCancel: _petDone,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size(w, h),
            painter: _LivingAxoPainter(_frame, widget.morph, widget.outfit, widget.shadow, widget.growth),
          ),
        ),
      ),
    );
  }
}

/// The pose and particles for the current frame; repaints its listeners.
class _Frame extends ChangeNotifier {
  var pose = AxoPose();
  final particles = <_Particle>[];

  void ping() => notifyListeners();

  void reset() {
    pose = AxoPose();
    particles.clear();
    notifyListeners();
  }
}

class _LivingAxoPainter extends CustomPainter {
  _LivingAxoPainter(this.frame, this.morph, this.outfit, this.shadow, this.growth) : super(repaint: frame);

  final _Frame frame;
  final AxoMorph morph;
  final AxoOutfit outfit;
  final Color? shadow;
  final double growth;

  @override
  void paint(Canvas canvas, Size size) {
    paintAxo(canvas, size, morph, outfit, frame.pose, shadow: shadow, growth: growth);
    if (frame.particles.isEmpty) return;
    final s = size.height / AxoGeometry.height;
    canvas.save();
    canvas.scale(s);
    canvas.translate(-AxoGeometry.left, -AxoGeometry.top);
    for (final p in frame.particles) {
      p.paint(canvas, frame.pose.time);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_LivingAxoPainter old) =>
      old.morph != morph || old.outfit != outfit || old.shadow != shadow || old.frame != frame || old.growth != growth;
}

/// The axolotl standing still, for small pictures and pickers.
class AxoAvatar extends StatelessWidget {
  const AxoAvatar({
    super.key,
    this.morph = AxoMorph.mist,
    this.outfit = AxoOutfit.none,
    this.height = 120,
    this.semanticLabel,
    this.headCentred = false,
    this.growth = 1,
  });

  final AxoMorph morph;
  final AxoOutfit outfit;
  final double height;
  final String? semanticLabel;

  /// How grown up it is, from 0, a newborn, to 1, grown (see [paintAxo]).
  final double growth;

  /// Puts the middle of the head in the middle of the box, for round
  /// frames. The body then runs off the bottom, so clip the frame.
  final bool headCentred;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      image: semanticLabel != null,
      excludeSemantics: true,
      child: CustomPaint(
        size: Size(height * LivingAxo.aspectRatio, height),
        painter: _StillAxoPainter(morph, outfit, headCentred: headCentred, growth: growth),
      ),
    );
  }
}

/// A round picture of the axolotl for profiles and lists: the middle of
/// its head is the middle of the circle, and the body runs off the bottom.
class AxoPortrait extends StatelessWidget {
  const AxoPortrait({
    super.key,
    required this.morph,
    this.outfit = AxoOutfit.none,
    this.size = 56,
    required this.background,
    this.ring,
    this.semanticLabel,
  });

  final AxoMorph morph;
  final AxoOutfit outfit;
  final double size;
  final Color background;

  /// A coloured ring round the edge, for a chosen one.
  final Color? ring;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      foregroundDecoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: ring ?? Colors.transparent, width: size / 24),
      ),
      child: OverflowBox(
        maxHeight: size,
        child: Center(
          child: AxoAvatar(
            morph: morph,
            outfit: outfit,
            height: size * 0.97,
            headCentred: true,
            semanticLabel: semanticLabel,
          ),
        ),
      ),
    );
  }
}

class _StillAxoPainter extends CustomPainter {
  _StillAxoPainter(this.morph, this.outfit, {this.headCentred = false, this.growth = 1});

  final AxoMorph morph;
  final AxoOutfit outfit;
  final bool headCentred;
  final double growth;

  static const _middle = Offset(
    AxoGeometry.left + AxoGeometry.width / 2,
    AxoGeometry.top + AxoGeometry.height / 2,
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    if (headCentred) {
      final shift = (_middle - AxoGeometry.headCentre) * (size.height / AxoGeometry.height);
      canvas.translate(shift.dx, shift.dy);
    }
    paintAxo(canvas, size, morph, outfit, AxoPose.rest, growth: growth);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_StillAxoPainter old) =>
      old.morph != morph || old.outfit != outfit || old.headCentred != headCentred || old.growth != growth;
}

enum _Kind { heart, bubble, sparkle, note, zed, food }

class _Particle {
  _Particle._(this.kind, this.start, this.life, this.x, this.y, this.drift, this.size);

  factory _Particle.heart(double start, double x, double y, math.Random rng) =>
      _Particle._(_Kind.heart, start, 1.4, x, y, (rng.nextDouble() - 0.5) * 60, 14 + rng.nextDouble() * 7);

  factory _Particle.bubble(double start, double x, double y, math.Random rng) =>
      _Particle._(_Kind.bubble, start, 2.6, x, y, 8 + rng.nextDouble() * 10, 5 + rng.nextDouble() * 6);

  factory _Particle.sparkle(double start, double x, double y, math.Random rng) =>
      _Particle._(_Kind.sparkle, start, 0.9, x, y, (rng.nextDouble() - 0.5) * 40, 8 + rng.nextDouble() * 8);

  factory _Particle.note(double start, double x, double y, math.Random rng) => _Particle._(
    _Kind.note,
    start,
    2.2,
    x,
    y,
    (x < 172 ? -1 : 1) * (14 + rng.nextDouble() * 16),
    11 + rng.nextDouble() * 4,
  );

  factory _Particle.food(double start, double x, double y, math.Random rng) =>
      _Particle._(_Kind.food, start, 0.55, x, y, 0, 13);

  factory _Particle.zed(double start, double x, double y, math.Random rng) =>
      _Particle._(_Kind.zed, start, 2.4, x, y, 26 + rng.nextDouble() * 10, 13 + rng.nextDouble() * 5);

  final _Kind kind;
  final double start;
  final double life;

  /// Starting point and sizes, in drawing units.
  final double x;
  final double y;
  final double drift;
  final double size;

  static const _heart = Color(0xFFFF8FB8);

  void paint(Canvas canvas, double t) {
    final u = (t - start) / life;
    if (u < 0 || u > 1) return;
    final fade = u < 0.15 ? u / 0.15 : (u > 0.7 ? (1 - u) / 0.3 : 1.0);
    switch (kind) {
      case _Kind.heart:
        final c = Offset(x + drift * u, y - 100 * Curves.easeOut.transform(u));
        final r = size * (0.6 + 0.4 * Curves.easeOutBack.transform(math.min(1, u * 3)));
        canvas.drawPath(heartPath(c, r), Paint()..color = _heart.withValues(alpha: fade));
      case _Kind.bubble:
        final c = Offset(
          x + (70 + drift) * math.pow(u, 0.6) + math.sin(u * math.pi * 3) * 4,
          y - 170 * math.pow(u, 1.3),
        );
        final r = size * (0.5 + 0.7 * math.min(1, u * 2));
        canvas.drawCircle(c, r, Paint()..color = Colors.white.withValues(alpha: 0.25 * fade));
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = Colors.white.withValues(alpha: 0.85 * fade),
        );
        canvas.drawCircle(
          c + Offset(-r * 0.35, -r * 0.35),
          r * 0.22,
          Paint()..color = Colors.white.withValues(alpha: 0.9 * fade),
        );
      case _Kind.sparkle:
        final grow = math.sin(math.pi * u);
        sparkle(
          canvas,
          Offset(x + drift * u, y - 30 * u),
          size * grow,
          const Color(0xFFFFE07A).withValues(alpha: fade),
        );
      case _Kind.note:
        final c = Offset(x + drift * u + math.sin(u * 7) * 5, y - 70 * u);
        final paint = Paint()..color = const Color(0xFF8F79F0).withValues(alpha: fade);
        canvas.drawOval(Rect.fromCenter(center: c, width: size, height: size * 0.75), paint);
        canvas.drawRect(Rect.fromLTWH(c.dx + size * 0.38, c.dy - size * 1.6, 2.6, size * 1.6), paint);
        canvas.drawPath(
          Path()
            ..moveTo(c.dx + size * 0.38, c.dy - size * 1.6)
            ..quadraticBezierTo(c.dx + size * 1.2, c.dy - size * 1.2, c.dx + size * 0.9, c.dy - size * 0.6),
          Paint()
            ..color = paint.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
      case _Kind.zed:
        final c = Offset(x + drift * u, y - 70 * u);
        final r = size * (0.7 + 0.5 * u) / 2;
        canvas.drawPath(
          Path()
            ..moveTo(c.dx - r, c.dy - r)
            ..lineTo(c.dx + r, c.dy - r)
            ..lineTo(c.dx - r, c.dy + r)
            ..lineTo(c.dx + r, c.dy + r),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.9 * fade)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.4
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
      case _Kind.food:
        // A little shrimp snack, falling into the open mouth.
        final c = Offset(x, y + (200 - y) * Curves.easeIn.transform(u));
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(u * 3);
        canvas.drawPath(
          Path()
            ..moveTo(-size, 0)
            ..quadraticBezierTo(-size * 0.2, -size * 1.1, size, -size * 0.2)
            ..quadraticBezierTo(size * 0.2, size * 0.5, -size, 0)
            ..close(),
          Paint()..color = const Color(0xFFFF8A5B),
        );
        canvas.drawCircle(Offset(size * 0.6, -size * 0.35), 1.8, Paint()..color = const Color(0xFF16141C));
        canvas.restore();
    }
  }
}
