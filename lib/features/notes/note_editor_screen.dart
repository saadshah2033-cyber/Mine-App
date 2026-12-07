import 'package:material_ui/material_ui.dart';

import '../../app/di.dart';
import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/common_widgets.dart';
import '../../models/note.dart';

class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({super.key, this.note});
  final Note? note;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  late final _title = TextEditingController(text: widget.note?.title);
  late final _content = TextEditingController(text: widget.note?.content);
  late String _category = widget.note?.category ?? AppDeps.settings.categories(AppConstants.moduleNote).first;
  late bool _pinned = widget.note?.isPinned ?? false;
  bool _saving = false;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _title.addListener(_markDirty);
    _content.addListener(_markDirty);
  }

  void _markDirty() => _dirty = true;

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_title.text.trim().isEmpty && _content.text.trim().isEmpty) {
      showMessage(context, 'Write a title or some content first.', error: true);
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final note = Note(
      id: widget.note?.id,
      title: _title.text.trim(),
      content: _content.text,
      category: _category,
      isPinned: _pinned,
      createdAt: widget.note?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await AppDeps.notes.run(() => AppDeps.notesRepo.save(note));
      _dirty = false;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, title: 'Delete note?', message: 'This note will be permanently deleted.');
    if (!ok || !mounted) return;
    try {
      await AppDeps.notes.run(() => AppDeps.notesRepo.delete(widget.note!.id!));
      _dirty = false;
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showMessage(context, friendlyError(e), error: true);
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await confirmDialog(context,
        title: 'Discard changes?', message: 'Your unsaved changes will be lost.', confirmLabel: 'Discard');
    if (discard && mounted) {
      _dirty = false;
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.note == null ? 'New note' : 'Edit note'),
          actions: [
            IconButton(
              tooltip: _pinned ? 'Unpin' : 'Pin',
              icon: Icon(_pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined),
              onPressed: () => setState(() {
                _pinned = !_pinned;
                _dirty = true;
              }),
            ),
            if (widget.note != null)
              IconButton(tooltip: 'Delete', icon: const Icon(Icons.delete_outline_rounded), onPressed: _delete),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.sentences,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            decoration: const InputDecoration(hintText: 'Title', border: InputBorder.none, enabledBorder: InputBorder.none, filled: false),
          ),
          CategoryDropdown(
            options: AppDeps.settings.categories(AppConstants.moduleNote),
            value: _category,
            onChanged: (v) => setState(() {
              _category = v;
              _dirty = true;
            }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            minLines: 12,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(hintText: 'Start writing…', alignLabelWithHint: true),
          ),
          if (widget.note != null) ...[
            const SizedBox(height: 12),
            Text(
              'Created ${Fmt.dateTime(widget.note!.createdAt)} · Edited ${Fmt.dateTime(widget.note!.updatedAt)}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
          ],
        ]),
      ),
    );
  }
}
