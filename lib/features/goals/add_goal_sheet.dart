import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/text_prompt.dart';
import 'goal.dart';
import 'goal_repository.dart';

Future<void> showAddGoalSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const _AddGoalSheet(),
  );
}

class _AddGoalSheet extends ConsumerStatefulWidget {
  const _AddGoalSheet();

  @override
  ConsumerState<_AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends ConsumerState<_AddGoalSheet> {
  final _title = TextEditingController();
  bool _daily = true;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty || _busy) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    // Saved to the device first and synced when online, so the sheet doesn't
    // wait for the server.
    ref
        .read(goalRepositoryProvider)
        .addGoal(title: title, repeatsDaily: _daily, today: ref.read(todayProvider))
        .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text('New goal', style: text.titleLarge),
          const SizedBox(height: 16),
          TextField(
            controller: _title,
            autofocus: true,
            maxLength: Goal.maxTitleLength,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            decoration: const InputDecoration(hintText: 'Drink a glass of water'),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _save(),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Every day'),
            subtitle: Text(_daily ? 'Comes back each morning' : 'Stays on your list until done'),
            value: _daily,
            onChanged: (v) => setState(() => _daily = v),
          ),
          const SizedBox(height: 8),
          Text('Ideas', style: text.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final idea in goalSuggestions)
                ActionChip(
                  label: Text(idea),
                  onPressed: () => setState(() {
                    _title.text = idea;
                    _title.selection = TextSelection.collapsed(offset: idea.length);
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _title.text.trim().isEmpty ? null : _save,
            child: const Text('Add goal'),
          ),
        ],
      ),
    );
  }
}

/// Asks for a goal's new title. Returns null if cancelled.
Future<String?> showGoalTitleDialog(BuildContext context, {required String initial}) {
  return showTextPrompt(context, title: 'Rename goal', initial: initial, maxLength: Goal.maxTitleLength);
}
