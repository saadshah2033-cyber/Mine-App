import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/note.dart';
import 'note_editor_screen.dart';

enum NoteSort {
  modified('Recently modified'),
  newest('Newest first'),
  oldest('Oldest first');

  const NoteSort(this.label);
  final String label;
}

Future<void> openNoteEditor(BuildContext context, [Note? note]) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorScreen(note: note)));

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _search = TextEditingController();
  String _query = '';
  String _category = 'All';
  NoteSort _sort = NoteSort.modified;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Note> _apply(List<Note> all) {
    final list = all
        .where((n) => _category == 'All' || n.category == _category)
        .where((n) =>
            _query.isEmpty ||
            n.title.toLowerCase().contains(_query) ||
            n.content.toLowerCase().contains(_query))
        .toList();
    int byDate(Note a, Note b) => switch (_sort) {
          NoteSort.modified => b.updatedAt.compareTo(a.updatedAt),
          NoteSort.newest => b.createdAt.compareTo(a.createdAt),
          NoteSort.oldest => a.createdAt.compareTo(b.createdAt),
        };
    list.sort((a, b) => a.isPinned != b.isPinned ? (a.isPinned ? -1 : 1) : byDate(a, b));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['All', ...AppDeps.settings.categories(AppConstants.moduleNote)];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        actions: [
          PopupMenuButton<NoteSort>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [for (final s in NoteSort.values) PopupMenuItem(value: s, child: Text(s.label))],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'notes-fab',
        tooltip: 'New note',
        onPressed: () => openNoteEditor(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: SearchField(
            controller: _search,
            hint: 'Search notes',
            onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
          ),
        ),
        ChoiceChips<String>(
          values: categories,
          selected: _category,
          label: (c) => c,
          onSelected: (c) => setState(() => _category = c),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: StoreBuilder<Note>(
            store: AppDeps.notes,
            builder: (context, all) {
              if (all.isEmpty) {
                return EmptyState(
                  icon: Icons.sticky_note_2_outlined,
                  title: 'No notes yet',
                  message: 'Capture ideas, plans and anything worth remembering.',
                  actionLabel: 'Write a note',
                  onAction: () => openNoteEditor(context),
                );
              }
              final notes = _apply(all);
              if (notes.isEmpty) {
                return const EmptyState(icon: Icons.search_off_rounded, title: 'No matches', message: 'Try a different search or category.');
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: notes.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, i) => NoteCard(note: notes[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class NoteCard extends StatelessWidget {
  const NoteCard({super.key, required this.note, this.compact = false});

  final Note note;
  final bool compact;

  Future<void> _togglePin(BuildContext context) async {
    try {
      await AppDeps.notes.run(() => AppDeps.notesRepo.save(note.copyWith(isPinned: !note.isPinned)));
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(BuildContext context) async {
    final ok = await confirmDialog(context, title: 'Delete note?', message: '"${note.displayTitle}" will be permanently deleted.');
    if (!ok) return;
    try {
      await AppDeps.notes.run(() => AppDeps.notesRepo.delete(note.id!));
      if (context.mounted) showMessage(context, 'Note deleted');
    } catch (e) {
      if (context.mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      onTap: () => openNoteEditor(context, note),
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (note.isPinned) ...[
                Icon(Icons.push_pin_rounded, size: 16, color: scheme.primary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(note.displayTitle,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              ),
            ]),
            if (note.content.trim().isNotEmpty && !compact) ...[
              const SizedBox(height: 6),
              Text(note.content.trim(), maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
            const SizedBox(height: 8),
            Text('${note.category} · ${Fmt.dateTime(note.updatedAt)}',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
          ]),
        ),
        if (!compact)
          PopupMenuButton<String>(
            tooltip: 'Note options',
            onSelected: (v) => v == 'pin' ? _togglePin(context) : _delete(context),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'pin', child: Text(note.isPinned ? 'Unpin' : 'Pin')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
      ]),
    );
  }
}
