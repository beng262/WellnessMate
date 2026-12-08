import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/axo/living_axo.dart';
import '../../core/providers.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import '../auth/auth_repository.dart';
import '../goals/goal_repository.dart';
import '../profile/profile_repository.dart';
import '../room/room_scene.dart';
import 'friends_repository.dart';

/// Friends: your code to share, a box to add someone by theirs, requests
/// waiting for you, and your friends' axolotls to visit and cheer on.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _code = TextEditingController();
  String? _myCode;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _setUp());
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Makes your code the first time, and shares your card with friends.
  Future<void> _setUp() async {
    final uid = ref.read(currentUidProvider);
    final profile = ref.read(profileProvider).value;
    if (uid == null || profile == null) return;
    final repo = ref.read(friendsRepositoryProvider);
    try {
      final code = await repo.ensureCode(uid, profile.friendCode);
      if (mounted) setState(() => _myCode = code);
      final stats = ref.read(petStatsProvider).value;
      await repo.publish(
        uid,
        FriendCard.of(
          profile,
          streak: stats?.streak ?? 0,
          weekDays: stats?.weekDays ?? 0,
          growth: stats?.growth ?? 1,
        ),
      );
    } catch (e, stack) {
      if (mounted) reportError(context, e, stack, message: "Couldn't reach your friends. Check your connection.");
    }
  }

  Future<void> _add() async {
    final uid = ref.read(currentUidProvider);
    final profile = ref.read(profileProvider).value;
    final code = FriendsRepository.normalise(_code.text);
    if (uid == null || profile == null) return;
    if (code.length != FriendsRepository.codeLength) {
      showMessage(context, 'Friend codes are ${FriendsRepository.codeLength} letters and numbers.');
      return;
    }
    if (code == _myCode) {
      showMessage(context, "That's your own code! Share it with a friend.");
      return;
    }
    setState(() => _sending = true);
    final repo = ref.read(friendsRepositoryProvider);
    try {
      final friend = await repo.lookup(code);
      if (!mounted) return;
      if (friend == null) {
        showMessage(context, 'No one has that code. Check it and try again.');
        return;
      }
      final stats = ref.read(petStatsProvider).value;
      await repo.sendRequest(
        from: uid,
        card: FriendCard.of(profile, streak: stats?.streak ?? 0, weekDays: stats?.weekDays ?? 0),
        to: friend,
      );
      _code.clear();
      if (mounted) showMessage(context, 'Request sent! When they say yes, you can visit each other.');
    } on FirebaseException catch (e, stack) {
      // Turned away by the rules: they've chosen not to hear from you.
      // Said the same way as any other request, so it gives nothing away.
      if (e.code != 'permission-denied') {
        if (mounted) reportError(context, e, stack, message: "Couldn't send that. Try again.");
      } else {
        _code.clear();
        if (mounted) showMessage(context, 'Request sent! When they say yes, you can visit each other.');
      }
    } catch (e, stack) {
      if (mounted) reportError(context, e, stack, message: "Couldn't send that. Try again.");
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final requests = ref.watch(friendRequestsProvider).value ?? const [];
    final friends = ref.watch(friendIdsProvider);
    final blocked = ref.watch(blockedProvider).value ?? const <String, String>{};
    final uid = ref.watch(currentUidProvider);

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [wm.track, wm.sky], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(18, 0, 18, 32 + MediaQuery.paddingOf(context).bottom),
            children: [
              Row(
                children: [
                  BackArrowButton(onPressed: () => context.pop()),
                  const SizedBox(width: 4),
                  Semantics(header: true, child: Text('Friends', style: wmTitle(26, Colors.white))),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Visit each other\'s axolotls, say hi and leave notes. Friends never see your goals or diary.',
                style: wmText(14, Colors.white.withValues(alpha: 0.95)),
              ),
              const SizedBox(height: 16),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Your friend code', style: wmTitle(17, wm.deep)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _myCode == null ? '...' : _myCode!.split('').join(' '),
                            style: wmTitle(30, wm.deep, weight: FontWeight.w700),
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: _myCode == null
                              ? null
                              : () {
                                  Clipboard.setData(ClipboardData(text: _myCode!));
                                  showMessage(context, 'Code copied. Send it to a friend!');
                                },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text('Copy'),
                          style: FilledButton.styleFrom(
                            backgroundColor: wm.deep,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Add a friend', style: wmTitle(17, wm.deep)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _code,
                            textCapitalization: TextCapitalization.characters,
                            autocorrect: false,
                            maxLength: 8,
                            style: wmTitle(20, wm.ink),
                            decoration: InputDecoration(
                              hintText: 'Their code',
                              counterText: '',
                              filled: true,
                              fillColor: wm.foam,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            onSubmitted: (_) => _add(),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton(
                          onPressed: _sending ? null : _add,
                          style: FilledButton.styleFrom(
                            backgroundColor: wm.deep,
                            minimumSize: const Size(0, 48),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                          ),
                          child: Text(_sending ? '...' : 'Send'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (requests.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Waiting for you', style: wmTitle(18, Colors.white)),
                const SizedBox(height: 8),
                for (final r in requests)
                  _Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        AxoPortrait(morph: r.morph, size: 54, background: wm.foam),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${r.name} and ${r.petName} want to be friends',
                            style: wmText(15, wm.ink, bold: true),
                          ),
                        ),
                        IconTap(
                          icon: Icons.close_rounded,
                          label: 'Decline, block or report',
                          color: wm.pale,
                          onPressed: uid == null
                              ? null
                              : () => showFriendMenu(context, ref, r.from, name: r.name, request: true),
                        ),
                        RoundIconButton(
                          icon: Icons.check_rounded,
                          label: 'Accept',
                          onPressed: uid == null
                              ? null
                              : () => ref
                                    .read(friendsRepositoryProvider)
                                    .accept(uid, r.from)
                                    .catchError(
                                      (Object e, StackTrace s) => reportError(mounted ? context : null, e, s),
                                    ),
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              Text('Your friends', style: wmTitle(18, Colors.white)),
              const SizedBox(height: 8),
              switch (friends) {
                AsyncData(value: final ids) when ids.isEmpty => _Card(
                  child: Column(
                    children: [
                      Icon(Icons.diversity_1_rounded, size: 40, color: wm.deep),
                      const SizedBox(height: 6),
                      Text('No friends here yet', style: wmTitle(17, wm.deep)),
                      const SizedBox(height: 2),
                      Text(
                        'Copy your code and send it to someone. Doing small things together is easier.',
                        style: wmText(14, wm.text),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                AsyncData(value: final ids) => Column(children: [for (final id in ids) _FriendTile(uid: id)]),
                AsyncError() => _Card(child: Text("Couldn't load your friends.", style: wmText(15, wm.text))),
                _ => const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator(color: Colors.white)),
                ),
              },
              if (blocked.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text('Blocked', style: wmTitle(18, Colors.white)),
                const SizedBox(height: 8),
                for (final MapEntry(key: other, value: name) in blocked.entries)
                  _Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Icon(Icons.block_rounded, color: wm.pale),
                        const SizedBox(width: 10),
                        Expanded(child: Text(name, style: wmText(15, wm.ink, bold: true))),
                        TextButton(
                          onPressed: uid == null
                              ? null
                              : () => ref
                                    .read(friendsRepositoryProvider)
                                    .unblock(uid, other)
                                    .catchError(
                                      (Object e, StackTrace s) => reportError(mounted ? context : null, e, s),
                                    ),
                          child: Text('Unblock', style: wmText(14, wm.base, bold: true)),
                        ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.margin});

  final Widget child;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: context.wm.deep.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 3)),
        ],
      ),
      child: child,
    );
  }
}

/// A friend's axolotl, how their week is going, and buttons to visit or cheer.
class _FriendTile extends ConsumerWidget {
  const _FriendTile({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wm = context.wm;
    final card = ref.watch(friendCardProvider(uid)).value;
    if (card == null) return const SizedBox.shrink();
    return _Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          AxoPortrait(morph: card.morph, outfit: card.outfit, size: 64, background: wm.foam),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${card.petName} & ${card.name}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: wmTitle(17, wm.deep),
                      ),
                    ),
                    IconTap(
                      icon: Icons.more_horiz_rounded,
                      label: 'Remove, block or report ${card.name}',
                      size: 22,
                      color: wm.pale,
                      onPressed: () => showFriendMenu(context, ref, uid, name: card.name),
                    ),
                  ],
                ),
                _WeekDots(days: card.weekDays),
                const SizedBox(height: 2),
                Text('${card.weekDays} of 7 days this week', style: wmText(12, wm.text)),
              ],
            ),
          ),
          Column(
            children: [
              RoundIconButton(
                icon: Icons.home_rounded,
                label: 'Visit ${card.petName}',
                size: 38,
                onPressed: () => visitFriend(context, ref, uid),
              ),
              RoundIconButton(
                icon: Icons.favorite_rounded,
                label: 'Cheer ${card.name} on',
                size: 38,
                filled: false,
                onPressed: () => sendCheer(context, ref, uid, card),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Container(
            width: 12,
            height: 12,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(color: i < days ? wm.deep : wm.light, shape: BoxShape.circle),
          ),
      ],
    );
  }
}

/// Removing, blocking or reporting [other]: a friend, or, with [request],
/// someone asking to be one. [note] is what they wrote, when it's a note
/// being reported.
Future<void> showFriendMenu(
  BuildContext context,
  WidgetRef ref,
  String other, {
  required String name,
  bool request = false,
  String? note,
}) async {
  final wm = context.wm;
  final uid = ref.read(currentUidProvider);
  if (uid == null) return;
  final repo = ref.read(friendsRepositoryProvider);
  void failed(Object e, StackTrace s) => reportError(context.mounted ? context : null, e, s);

  Widget row(BuildContext sheet, IconData icon, String title, String about, String choice) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: wm.deep),
    title: Text(title, style: wmText(16, wm.ink, bold: true)),
    subtitle: Text(about, style: wmText(13, wm.text)),
    onTap: () => Navigator.of(sheet).pop(choice),
  );

  final choice = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(name, style: wmTitle(20, wm.deep))),
            if (request)
              row(sheet, Icons.close_rounded, 'Not now', 'Turns the request down. They can ask again.', 'remove')
            else if (note == null)
              row(
                sheet,
                Icons.person_remove_rounded,
                'Remove as a friend',
                "You stop seeing each other's axolotls. A code makes you friends again.",
                'remove',
              ),
            row(
              sheet,
              Icons.block_rounded,
              'Block',
              "They can't ask to be friends or send you anything. They aren't told.",
              'block',
            ),
            row(
              sheet,
              Icons.flag_rounded,
              'Report',
              note == null ? 'Tell us about something that was not okay.' : 'Tell us this note was not okay.',
              'report',
            ),
          ],
        ),
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  switch (choice) {
    case 'remove' when request:
      repo.decline(uid, other).catchError(failed);
    case 'remove':
      repo.unfriend(uid, other).catchError(failed);
      showMessage(context, '$name is no longer a friend.');
    case 'block':
      repo.block(uid, other, name: name).catchError(failed);
      showMessage(context, '$name is blocked. You can undo this at the bottom of Friends.');
    case 'report':
      final reason = await showModalBottomSheet<ReportReason>(
        context: context,
        backgroundColor: Colors.white,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('What was wrong?', style: wmTitle(20, wm.deep))),
                const SizedBox(height: 4),
                Text(
                  'Your report goes to the people who run WellnessMate${note == null ? '' : ', with the note'}. '
                  '$name is not told.',
                  style: wmText(14, wm.text),
                ),
                for (final r in ReportReason.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(r.label, style: wmText(16, wm.ink, bold: true)),
                    trailing: Icon(Icons.chevron_right_rounded, color: wm.pale),
                    onTap: () => Navigator.of(sheet).pop(r),
                  ),
              ],
            ),
          ),
        ),
      );
      if (reason == null || !context.mounted) return;
      repo.report(from: uid, about: other, reason: reason, note: note).catchError(failed);
      showMessage(
        context,
        'Reported. Thank you for telling us.',
        action: SnackBarAction(
          label: 'Block too',
          onPressed: () => repo.block(uid, other, name: name).catchError(failed),
        ),
      );
  }
}

/// Goes round to a friend's room, once your axolotl is old enough: a teen,
/// after [AxoStage.teen] days of showing up.
void visitFriend(BuildContext context, WidgetRef ref, String friendUid) {
  final stats = ref.read(petStatsProvider).value;
  final pet = ref.read(profileProvider).value?.petName ?? 'Your axolotl';
  if (stats != null && !stats.stage.canVisit) {
    final left = AxoStage.teen.from - stats.activeDays;
    showMessage(
      context,
      '$pet can go visiting as a teen: $left more ${left == 1 ? 'day' : 'days'} of showing up.',
    );
    return;
  }
  context.push(Routes.friend(friendUid));
}

/// Picks something to send, with a note if you like, and sends it.
Future<void> sendCheer(BuildContext context, WidgetRef ref, String friendUid, FriendCard card) async {
  final wm = context.wm;
  final note = TextEditingController();
  final kind = await showModalBottomSheet<Cheer>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (sheet) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Send ${card.name} something', style: wmTitle(20, wm.deep)),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                maxLength: Cheer.maxNote,
                maxLines: 3,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                style: wmText(16, wm.ink),
                decoration: InputDecoration(
                  hintText: 'Add a note (if you like)',
                  hintStyle: wmText(16, wm.pale),
                  filled: true,
                  fillColor: wm.foam,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              Text('Keep it kind. Notes can be reported.', style: wmText(12, wm.pale)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in Cheer.prompts)
                    ActionChip(
                      avatar: Icon(_cheerIcons[c], color: _cheerColors[c], size: 20),
                      label: Text(c.message, style: wmText(15, wm.ink, bold: true)),
                      backgroundColor: wm.foam,
                      side: BorderSide.none,
                      shape: const StadiumBorder(),
                      onPressed: () => Navigator.pop(sheet, c),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  final text = note.text;
  note.dispose();
  if (kind == null || !context.mounted) return;
  final uid = ref.read(currentUidProvider);
  final me = ref.read(profileProvider).value;
  if (uid == null || me == null) return;
  ref
      .read(friendsRepositoryProvider)
      .cheer(from: uid, fromName: me.name.split(' ').first, to: friendUid, kind: kind, note: text)
      .catchError((Object e, StackTrace s) => reportError(null, e, s));
  showMessage(context, 'Sent "${kind.message}" to ${card.name}${text.trim().isEmpty ? '' : ', with your note'}.');
}

const _cheerIcons = {
  Cheer.hi: Icons.waving_hand_rounded,
  Cheer.glad: Icons.sentiment_very_satisfied_rounded,
  Cheer.missedYou: Icons.volunteer_activism_rounded,
  Cheer.loveYou: Icons.favorite_rounded,
  Cheer.wishYouWereHere: Icons.flight_rounded,
  Cheer.bubble: Icons.bubble_chart_rounded,
  Cheer.heart: Icons.favorite_border_rounded,
  Cheer.star: Icons.star_rounded,
  Cheer.visit: Icons.home_rounded,
};
const _cheerColors = {
  Cheer.hi: Color(0xFFF5A524),
  Cheer.glad: Color(0xFF2FBF98),
  Cheer.missedYou: Color(0xFF8B7CF6),
  Cheer.loveYou: Color(0xFFFF6FA0),
  Cheer.wishYouWereHere: Color(0xFF5B8DEF),
  Cheer.bubble: Color(0xFF26B5C7),
  Cheer.heart: Color(0xFFFF6FA0),
  Cheer.star: Color(0xFFFFB12E),
  Cheer.visit: Color(0xFF5B8DEF),
};

/// A friend's room, with their axolotl in it and yours visiting. Going
/// round lets them know: your axolotl turns up in their room too, once a
/// day at most.
class FriendRoomScreen extends ConsumerStatefulWidget {
  const FriendRoomScreen({super.key, required this.uid});

  final String uid;

  @override
  ConsumerState<FriendRoomScreen> createState() => _FriendRoomScreenState();
}

class _FriendRoomScreenState extends ConsumerState<FriendRoomScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _letThemKnow());
  }

  void _letThemKnow() {
    final uid = ref.read(currentUidProvider);
    final me = ref.read(profileProvider).value;
    if (uid == null || me == null) return;
    final prefs = ref.read(sharedPreferencesProvider);
    final key = 'visited_${widget.uid}';
    final today = ref.read(todayProvider);
    if (prefs.getString(key) == today) return;
    prefs.setString(key, today);
    ref
        .read(friendsRepositoryProvider)
        .cheer(from: uid, fromName: me.name.split(' ').first, to: widget.uid, kind: Cheer.visit)
        .catchError((Object e, StackTrace s) => reportError(null, e, s));
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final card = ref.watch(friendCardProvider(widget.uid)).value;
    final me = ref.watch(profileProvider).value;
    final growth = ref.watch(petStatsProvider).value?.growth ?? 1;
    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [wm.track, wm.sky], begin: Alignment.topCenter, end: Alignment.bottomCenter),
        ),
        child: SafeArea(
          child: card == null
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : Column(
                  children: [
                    Row(
                      children: [
                        BackArrowButton(onPressed: () => context.pop()),
                        Expanded(child: Text("${card.petName}'s room", style: wmTitle(24, Colors.white))),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                          height: 340,
                          child: RoomScene(
                            setup: card.room,
                            morph: card.morph,
                            outfit: card.outfit,
                            guest: me == null
                                ? null
                                : Guest(morph: me.morph, outfit: me.outfit, name: me.petName, growth: growth),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (me != null) Text('${me.petName} is visiting ${card.petName}', style: wmTitle(17, Colors.white)),
                    const SizedBox(height: 4),
                    Text(
                      '${card.name} has shown up ${card.weekDays} of 7 days this week',
                      style: wmText(15, Colors.white),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: () => sendCheer(context, ref, widget.uid, card),
                          icon: const Icon(Icons.edit_note_rounded),
                          label: Text('Leave ${card.name} a note'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: wm.deep,
                            textStyle: wmTitle(18, wm.deep),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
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
