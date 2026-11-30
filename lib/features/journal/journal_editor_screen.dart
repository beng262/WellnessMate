import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/feedback.dart';
import 'journal_entry.dart';
import 'journal_repository.dart';

/// Writes a new entry, or edits one when [entryId] is given.
class JournalEditorScreen extends ConsumerStatefulWidget {
  const JournalEditorScreen({super.key, this.entryId});

  final String? entryId;

  @override
  ConsumerState<JournalEditorScreen> createState() => _JournalEditorScreenState();
}

class _JournalEditorScreenState extends ConsumerState<JournalEditorScreen> {
  final _text = TextEditingController();
  Mood _mood = Mood.happy;
  JournalEntry? _original;
  bool _loaded = false;

  bool get _isNew => widget.entryId == null;

  @override
  void initState() {
    super.initState();
    if (_isNew) _loaded = true;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _load(JournalEntry entry) {
    _original = entry;
    _text.text = entry.text;
    _mood = entry.mood;
    _loaded = true;
  }

  void _save() {
    final text = _text.text.trim();
    if (text.isEmpty) {
      showMessage(context, 'Write a few words first.');
      return;
    }
    final repo = ref.read(journalRepositoryProvider);
    final Future<void> write = _original == null
        ? repo.add(text: text, mood: _mood, date: ref.read(clockProvider)())
        : repo.update(JournalEntry(id: _original!.id, text: text, mood: _mood, date: _original!.date));
    write.catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    context.pop();
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: const Text("It can't be brought back."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    ref
        .read(journalRepositoryProvider)
        .delete(widget.entryId!)
        .catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isNew && !_loaded) {
      final entry = ref.watch(journalEntryProvider(widget.entryId!));
      switch (entry) {
        case AsyncData(value: final JournalEntry e):
          _load(e);
        case AsyncData():
          return Scaffold(
            appBar: AppBar(),
            body: const ErrorView(message: 'This entry was deleted.'),
          );
        case AsyncError():
          return Scaffold(appBar: AppBar(), body: const ErrorView());
        default:
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
      }
    }

    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final date = _original?.date ?? ref.read(clockProvider)();
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.MMMMEEEEd().format(date)),
        actions: [
          if (!_isNew) IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline), onPressed: _delete),
          TextButton(onPressed: _save, child: const Text('Save')),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text('How did today feel?', style: text.titleMedium),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final mood in Mood.values)
                  Semantics(
                    button: true,
                    selected: _mood == mood,
                    label: mood.label,
                    excludeSemantics: true,
                    child: GestureDetector(
                      onTap: () => setState(() => _mood = mood),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _mood == mood ? context.pond.water : Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _mood == mood ? scheme.primary : scheme.outlineVariant,
                            width: 2,
                          ),
                        ),
                        child: Image.asset(mood.asset, width: 44, height: 44),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(_mood.label, style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _text,
              autofocus: _isNew,
              minLines: 8,
              maxLines: null,
              maxLength: JournalEntry.maxLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(hintText: 'What happened today? What helped?'),
            ),
          ],
        ),
      ),
    );
  }
}
