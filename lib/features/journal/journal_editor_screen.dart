import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers.dart';
import '../../core/theme/wm_palette.dart';
import '../../core/widgets/feedback.dart';
import '../../core/widgets/wm.dart';
import 'journal_entry.dart';
import 'journal_repository.dart';

/// Starters for a diary entry: small, kind, and about what went okay.
const diaryPrompts = [
  'One thing that went okay today:',
  'Something I am grateful for:',
  'A small win:',
  'Something I am looking forward to:',
  'What I would tell a friend who felt like me:',
];

/// Writes a new diary entry, or edits one when [entryId] is given.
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
      showMessage(context, 'Please write a few words for your diary entry.');
      return;
    }
    final repo = ref.read(journalRepositoryProvider);
    final Future<void> write = _original == null
        ? repo.add(text: text, mood: _mood, date: ref.read(clockProvider)())
        : repo.update(JournalEntry(id: _original!.id, text: text, mood: _mood, date: _original!.date));
    write.catchError((Object e, StackTrace stack) => reportError(null, e, stack));
    context.pop();
    showMessage(context, 'Diary entry saved!');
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
    final wm = context.wm;

    Widget page(Widget child) => Scaffold(
      backgroundColor: wm.base,
      body: SafeArea(child: child),
    );

    if (!_isNew && !_loaded) {
      final entry = ref.watch(journalEntryProvider(widget.entryId!));
      switch (entry) {
        case AsyncData(value: final JournalEntry e):
          _load(e);
        case AsyncData():
          return page(const ErrorView(message: 'This entry was deleted.', light: true));
        case AsyncError():
          return page(const ErrorView(light: true));
        default:
          return page(const Center(child: CircularProgressIndicator(color: Colors.white)));
      }
    }

    final date = _original?.date ?? ref.read(clockProvider)();
    final heading = wmText(18, wm.base, bold: true);

    return page(
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: () => context.pop(),
                  icon: const Icon(Icons.arrow_back, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _isNew ? 'New Diary Entry' : DateFormat('EEEE d MMMM').format(date),
                    style: wmText(24, Colors.white, bold: true),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!_isNew)
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline, color: Colors.white),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            WhiteBox(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How are you feeling?', style: heading),
                  const SizedBox(height: 15),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final mood in Mood.values)
                        Semantics(
                          button: true,
                          selected: _mood == mood,
                          label: mood.label,
                          onTap: () => setState(() => _mood = mood),
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: () => setState(() => _mood = mood),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: _mood == mood ? wm.light : Colors.transparent,
                                borderRadius: BorderRadius.circular(15),
                                border: Border.all(
                                  color: _mood == mood ? wm.base : Colors.grey.shade300,
                                  width: 2,
                                ),
                              ),
                              child: Image.asset(mood.asset, width: 40, height: 40),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(child: Text(_mood.label, style: wmText(15, wm.text))),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: WhiteBox(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Write about your day:', style: heading),
                    const SizedBox(height: 8),
                    // Gentle prompts for when the page feels blank.
                    SizedBox(
                      height: 34,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final prompt in diaryPrompts)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                label: Text(prompt, style: wmText(13, wm.deep)),
                                backgroundColor: wm.foam,
                                side: BorderSide.none,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                                onPressed: () {
                                  final current = _text.text.trimRight();
                                  _text.text = current.isEmpty ? '$prompt ' : '$current\n$prompt ';
                                  _text.selection = TextSelection.collapsed(offset: _text.text.length);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        autofocus: _isNew,
                        maxLines: null,
                        expands: true,
                        maxLength: JournalEntry.maxLength,
                        textAlignVertical: TextAlignVertical.top,
                        textCapitalization: TextCapitalization.sentences,
                        style: wmText(16, const Color(0xDD000000)),
                        decoration: const InputDecoration(
                          hintText: 'Tell me about your day...',
                          hintStyle: TextStyle(color: Colors.grey, fontSize: 16),
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: wm.light,
                  foregroundColor: wm.base,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                ),
                child: const Text('Save Entry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
