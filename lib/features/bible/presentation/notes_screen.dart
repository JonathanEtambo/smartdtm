import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../data/local_bible_store.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({
    super.key,
    this.embedded = false,
    this.videoId,
    this.verse,
    this.verses = const [],
  });
  final bool embedded;
  final String? videoId;
  final BibleVerse? verse;
  final List<BibleVerse> verses;
  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> with WidgetsBindingObserver {
  late final Future<LocalBibleStore> opening = LocalBibleStore.open();
  LocalBibleStore? store;
  final search = TextEditingController();
  int? editing;
  final title = TextEditingController(), body = TextEditingController();
  Timer? pending;
  String? selectedReference;
  bool attachedVerse = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _save();
  }

  @override
  void dispose() {
    _save();
    WidgetsBinding.instance.removeObserver(this);
    pending?.cancel();
    search.dispose();
    title.dispose();
    body.dispose();
    super.dispose();
  }

  void _save() {
    if (store != null && editing != null) {
      store!.saveNote(editing!, title.text, body.text);
    }
  }

  void _schedule() {
    pending?.cancel();
    pending = Timer(const Duration(milliseconds: 700), _save);
    setState(() {});
  }

  void _edit(BibleNote note) {
    _save();
    pending?.cancel();
    editing = note.id;
    title.text = note.title;
    body.text = note.body;
    selectedReference = note.references.join(', ');
    final incoming = [
      if (widget.verse != null) widget.verse!,
      ...widget.verses,
    ];
    if (incoming.isNotEmpty && !attachedVerse) {
      for (final verse in incoming) {
        store!.attachVerse(note.id, verse);
      }
      selectedReference = [
        selectedReference,
        ...incoming.map((v) => v.key),
      ].where((v) => v != null && v.isNotEmpty).join(', ');
      attachedVerse = true;
    }
    setState(() {});
  }

  void _new() {
    final id = store!.createNote(videoId: widget.videoId);
    final note = store!.notes().firstWhere((n) => n.id == id);
    _edit(note);
  }

  Future<void> _delete(BibleNote note) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer cette note ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    pending?.cancel();
    store!.deleteNote(note.id);
    if (editing == note.id) editing = null;
    if (mounted) setState(() {});
  }

  Future<void> _export(BibleNote note, bool pdf) async {
    _save();
    final directory = await getTemporaryDirectory();
    final filename = 'losambo_note_${note.id}.${pdf ? 'pdf' : 'txt'}';
    final file = File('${directory.path}${Platform.pathSeparator}$filename');
    final currentTitle = editing == note.id ? title.text : note.title;
    final currentBody = editing == note.id ? body.text : note.body;
    final refs = note.references.join(', ');
    if (pdf) {
      final document = pw.Document();
      document.addPage(
        pw.MultiPage(
          build: (_) => [
            pw.Header(
              level: 0,
              text: currentTitle.isEmpty
                  ? 'Note SmartDTM'
                  : currentTitle,
            ),
            if (refs.isNotEmpty) pw.Paragraph(text: refs),
            pw.Paragraph(text: currentBody),
          ],
        ),
      );
      await file.writeAsBytes(await document.save(), flush: true);
    } else {
      await file.writeAsString(
        '$currentTitle\n\n$refs\n\n$currentBody',
        flush: true,
      );
    }
    if (!mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: currentTitle.isEmpty ? 'Note SmartDTM' : currentTitle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<LocalBibleStore>(
    future: opening,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Center(child: Text('Bloc-notes local indisponible.'));
      }
      if (!snapshot.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      store ??= snapshot.data!;
      final notes = store!.notes(query: search.text);
      final selected = editing == null
          ? null
          : store!.notes().where((n) => n.id == editing).firstOrNull;
      final content = editing != null && selected != null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Toutes les notes',
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () {
                        _save();
                        setState(() => editing = null);
                      },
                    ),
                    const Expanded(child: Text('Modifier la note')),
                    IconButton(
                      tooltip: 'Supprimer',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _delete(selected),
                    ),
                  ],
                ),
                TextField(
                  controller: title,
                  onChanged: (_) => _schedule(),
                  decoration: const InputDecoration(
                    labelText: 'Titre',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                if (selectedReference?.isNotEmpty == true)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(selectedReference!),
                  ),
                TextField(
                  controller: body,
                  onChanged: (_) => _schedule(),
                  keyboardType: TextInputType.multiline,
                  minLines: 8,
                  maxLines: null,
                  decoration: const InputDecoration(
                    labelText: 'Votre note',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('Enregistrement automatique local'),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      onPressed: () => _export(selected, false),
                      icon: const Icon(Icons.text_snippet_outlined),
                      label: const Text('Exporter TXT'),
                    ),
                    TextButton.icon(
                      onPressed: () => _export(selected, true),
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: const Text('Exporter PDF'),
                    ),
                  ],
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Rechercher dans les notes',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _new,
                  icon: const Icon(Icons.add),
                  label: const Text('Nouvelle note'),
                ),
                if (widget.verse != null || widget.verses.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'À associer : ${[if (widget.verse != null) widget.verse!, ...widget.verses].map((v) => v.reference).join(', ')}',
                    ),
                  ),
                if (notes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('Aucune note pour le moment.')),
                  ),
                for (final note in notes)
                  Card(
                    child: ListTile(
                      title: Text(
                        note.title.isEmpty ? 'Sans titre' : note.title,
                      ),
                      subtitle: Text(
                        note.references.isNotEmpty
                            ? note.references.join(', ')
                            : note.body,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () => _edit(note),
                      trailing: IconButton(
                        tooltip: 'Supprimer',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(note),
                      ),
                    ),
                  ),
              ],
            );
      return widget.embedded
          ? content
          : Scaffold(
              appBar: AppBar(title: const Text('Bloc-notes')),
              body: SafeArea(child: content),
            );
    },
  );
}
