import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/feedback.dart';
import 'journal_entry.dart';
import 'journal_repository.dart';

class JournalScreen extends ConsumerWidget {
  const JournalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(journalEntriesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Journal')),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: null, // two tabs have one; a shared tag breaks page transitions
        onPressed: () => context.push(Routes.newEntry),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Write'),
      ),
      body: switch (entries) {
        AsyncError() => ErrorView(onRetry: () => ref.invalidate(journalEntriesProvider)),
        AsyncData(:final value) when value.isEmpty => const _EmptyJournal(),
        AsyncData(:final value) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          itemCount: value.length,
          separatorBuilder: (context, index) => const SizedBox(height: 10),
          itemBuilder: (context, index) => _EntryCard(entry: value[index]),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({required this.entry});

  final JournalEntry entry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.entry(entry.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(entry.mood.asset, width: 40, height: 40, semanticLabel: entry.mood.label),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      DateFormat.MMMMEEEEd().format(entry.date),
                      style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(entry.text, maxLines: 4, overflow: TextOverflow.ellipsis, style: text.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyJournal extends StatelessWidget {
  const _EmptyJournal();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: context.pond.water, shape: BoxShape.circle),
              child: Image.asset(Mood.happy.asset, width: 56, height: 56),
            ),
            const SizedBox(height: 16),
            Text('Your first page', style: text.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Write one line about today. Nobody else can read it.',
              textAlign: TextAlign.center,
              style: text.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
