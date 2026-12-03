import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/text_prompt.dart';
import '../../core/widgets/wm.dart';
import 'goal.dart';
import 'goal_look.dart';
import 'goal_repository.dart';

/// Suggestions someone has dismissed with the little cross. Kept on the device.
final hiddenSuggestionsProvider = NotifierProvider<HiddenSuggestions, Set<String>>(HiddenSuggestions.new);

class HiddenSuggestions extends Notifier<Set<String>> {
  static const _key = 'hidden_suggestions';

  @override
  Set<String> build() => (ref.watch(sharedPreferencesProvider).getStringList(_key) ?? const []).toSet();

  Future<void> hide(String suggestion) async {
    state = {...state, suggestion};
    await ref.read(sharedPreferencesProvider).setStringList(_key, state.toList());
  }
}

/// The new goal page: a white card to type in, Repeat, Add, and suggestions.
class AddGoalScreen extends ConsumerStatefulWidget {
  const AddGoalScreen({super.key});

  @override
  ConsumerState<AddGoalScreen> createState() => _AddGoalScreenState();
}

class _AddGoalScreenState extends ConsumerState<AddGoalScreen> {
  final _title = TextEditingController();
  bool _repeat = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _add() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      showMessage(context, 'Type a goal first.');
      return;
    }
    // Saved to the device first and synced when online, so the page doesn't
    // wait for the server.
    ref
        .read(goalRepositoryProvider)
        .addGoal(title: title, repeatsDaily: _repeat, today: ref.read(todayProvider))
        .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final wm = context.wm;
    final hidden = ref.watch(hiddenSuggestionsProvider);
    final suggestions = [
      for (final s in goalSuggestions)
        if (!hidden.contains(s)) s,
    ];

    return Scaffold(
      body: PageBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const SizedBox(height: 20),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                constraints: const BoxConstraints(maxWidth: 340),
                height: 240,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 20, left: 20, right: 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Image.asset('images/target.png', width: 50, height: 50),
                          ImageButton(
                            asset: 'images/exit1.png',
                            label: 'Close',
                            onPressed: () => context.pop(),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: TextField(
                        controller: _title,
                        autofocus: true,
                        maxLength: Goal.maxTitleLength,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _add(),
                        onChanged: (_) => setState(() {}),
                        style: wmText(16, wm.text, bold: true),
                        decoration: InputDecoration(
                          hintText: 'Add a new goal...',
                          hintStyle: wmText(16, wm.text, bold: true),
                          border: InputBorder.none,
                          counterText: '',
                        ),
                      ),
                    ),
                    const Spacer(),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 20, 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Semantics(
                            toggled: _repeat,
                            label: 'Repeat every day',
                            excludeSemantics: true,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => setState(() => _repeat = !_repeat),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Row(
                                  children: [
                                    Image.asset(
                                      'images/refresh.png',
                                      width: 24,
                                      height: 24,
                                      color: _repeat ? null : wm.mist,
                                      colorBlendMode: BlendMode.srcIn,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _repeat ? 'Repeats every day' : 'Repeat',
                                      style: wmText(14, _repeat ? wm.bar : wm.mist),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: 'Add goal',
                            excludeSemantics: true,
                            child: Material(
                              color: _title.text.trim().isEmpty ? wm.mist : wm.text,
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(20),
                                onTap: _add,
                                child: SizedBox(
                                  width: 60,
                                  height: 30,
                                  child: Center(child: Text('Add', style: wmText(14, Colors.white, bold: true))),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Suggestions:', style: wmText(20, Colors.white, bold: true)),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.paddingOf(context).bottom),
                  itemCount: suggestions.length,
                  itemBuilder: (context, index) {
                    final text = suggestions[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Material(
                        color: Colors.white,
                        elevation: 2,
                        shadowColor: wm.deep.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() {
                            _title.text = text;
                            _title.selection = TextSelection.collapsed(offset: text.length);
                          }),
                          child: SizedBox(
                            height: 52,
                            child: Row(
                              children: [
                                const SizedBox(width: 8),
                                Builder(
                                  builder: (context) {
                                    final look = goalLook(text);
                                    return Container(
                                      width: 34,
                                      height: 34,
                                      decoration: BoxDecoration(
                                        color: look.color.withValues(alpha: 0.14),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(look.icon, size: 19, color: look.color),
                                    );
                                  },
                                ),
                                const SizedBox(width: 10),
                                Expanded(child: Text(text, style: wmText(15, wm.ink, bold: true))),
                                ImageButton(
                                  asset: 'images/exit1.png',
                                  label: 'Hide "$text"',
                                  onPressed: () => ref.read(hiddenSuggestionsProvider.notifier).hide(text),
                                ),
                                const SizedBox(width: 4),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for a goal's new title. Returns null if cancelled.
Future<String?> showGoalTitleDialog(BuildContext context, {required String initial}) {
  return showTextPrompt(context, title: 'Rename goal', initial: initial, maxLength: Goal.maxTitleLength);
}
