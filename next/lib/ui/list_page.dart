// A whole cast at once: a list pasted in, opened from a file, or sent here
// from another app. SYL shows what it made of it before anything is saved.

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../core/cast_list.dart';
import '../core/looks.dart';
import '../core/model.dart';
import '../core/relations.dart';
import 'face.dart';
import 'theme.dart';
import 'widgets.dart';

String readText(List<int> bytes) {
  try {
    return utf8.decode(bytes);
  } on FormatException {
    return latin1.decode(bytes);
  }
}

class ListPage extends StatefulWidget {
  const ListPage({super.key, this.bookId, this.text = '', this.title = '', this.at = ''});

  /// The book it's for. Null makes a new one.
  final String? bookId;
  final String text, title, at;
  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  late final _text = TextEditingController(text: widget.text);
  late final _title = TextEditingController(text: widget.title);
  late final _at = TextEditingController(text: widget.at);
  late CastList _list = readCastList(widget.text);
  String? _problem;

  @override
  void initState() {
    super.initState();
    _fill(CastList());
    _text.addListener(() {
      final before = _list;
      setState(() {
        _list = readCastList(_text.text);
        _fill(before);
      });
    });
    _title.addListener(() => setState(() {}));
    _at.addListener(() => setState(() {}));
  }

  /// Fills in what the list says, unless the reader typed something else.
  void _fill(CastList before) {
    if (_title.text.trim().isEmpty || _title.text == before.title) _title.text = _list.title;
    final last = _list.lastChapter;
    if (_at.text.trim().isEmpty || _at.text == '${before.lastChapter}') _at.text = last == 0 ? '' : '$last';
  }

  @override
  void dispose() {
    for (final c in [_text, _title, _at]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _file() async {
    setState(() => _problem = null);
    try {
      final picked = await FilePicker.pickFiles();
      if (picked.isEmpty) return;
      final bytes = await picked.first.readAsBytes();
      if (!mounted) return;
      if (bytes.length > 2000000 || bytes.take(4000).contains(0)) {
        return setState(() => _problem = "That isn't a text file. A .txt, .csv or .md file works.");
      }
      _text.text = readText(bytes);
    } catch (_) {
      if (mounted) setState(() => _problem = "SYL couldn't open that file.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final given = store.lib.book(widget.bookId);
    final twin = given ?? store.sameBook(_title.text);
    final here = twin == null
        ? const <String>{}
        : {for (final x in store.cast(twin).people) for (final n in x.allNames) n.toLowerCase()};
    final fresh = [for (final x in _list.people) if (!here.contains(x.name.toLowerCase())) x];
    final old = _list.people.length - fresh.length;
    final title = _title.text.trim();
    final undated = _list.people.where((x) => x.chapter == null).length;

    void save() {
      final r = store.addCastList(_list, into: twin, title: title, chapter: int.tryParse(_at.text.trim()));
      showSlip(
          context,
          [
            if (r.people > 0) '${peopleCount(r.people)} added',
            if (r.ties > 0) plural(r.ties, 'connection'),
            if (r.people == 0 && r.ties == 0) 'Everyone was already there',
          ].join(', '),
          onUndo: r.people + r.ties == 0 ? null : store.undo);
      Navigator.pop(context, r.book.id);
    }

    return KeepsWords(
      typed: _text.text.trim().isNotEmpty && _text.text != widget.text,
      again: () => ListPage(bookId: widget.bookId, text: _text.text, title: _title.text, at: _at.text),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            const PageTop('A list of characters', close: true),
            Expanded(
              child: Narrow(
                fill: true,
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  if (_list.people.isEmpty) ...[
                    Text('Paste it, or open the file. One person on each line. Groups, chapters and how people are connected come along too.',
                        style: text(19, color: p.ink)),
                    const SizedBox(height: 14),
                  ] else ...[
                    _Crowd(_list.people),
                    const SizedBox(height: 8),
                    Text(peopleCount(_list.people.length), style: sign(34, color: p.ink)),
                    Text(
                        [
                          if (_list.groups.isNotEmpty) plural(_list.groups.length, 'group'),
                          if (_list.ties.isNotEmpty) plural(_list.ties.length, 'connection'),
                          if (_list.lastChapter > 0) 'met up to chapter ${_list.lastChapter}',
                        ].join(', '),
                        style: text(19, color: p.ink)),
                    if (old > 0) Text('$old of them ${old == 1 ? 'is' : 'are'} on the map already and won\'t change.', style: text(18, color: p.ink)),
                    if (undated > 0 && _list.lastChapter > 0)
                      Text('${peopleCount(undated)} with no chapter will be there from the start.', style: text(18, color: p.ink)),
                    if (_list.onlyInTies.isNotEmpty)
                      Text('Only in the connections, and added too: ${_list.onlyInTies.join(', ')}.', style: text(18, color: p.ink)),
                    const SizedBox(height: 14),
                    if (given == null) ...[
                      Field(controller: _title, label: 'Which book?', hint: 'Title', style: sign(26, color: p.ink), caps: TextCapitalization.words),
                      const SizedBox(height: 14),
                      if (twin == null) ...[
                        Field(controller: _at, label: 'Which chapter are you on?', hint: '1', keyboard: TextInputType.number),
                        const SizedBox(height: 14),
                      ] else ...[
                        Label('${twin.title} is on your shelf. New people go on its map.'),
                        const SizedBox(height: 14),
                      ],
                    ],
                  ],
                  if (_list.unread.isNotEmpty) ...[
                    Material(
                      color: p.land,
                      shape: const Cut(7, 5),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text("SYL couldn't read ${_list.unread.length == 1 ? 'this line' : 'these ${_list.unread.length} lines'}",
                              style: sign(21, color: p.ink)),
                          for (final l in _list.unread.take(8)) Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: text(17.5, color: p.ink)),
                          const SizedBox(height: 4),
                          Text('Change them below, or leave them out.', style: text(17, color: p.ink)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Slab(_text.text.trim().isEmpty ? 'Open a file' : 'Open another file', size: 20, onTap: _file),
                  if (_problem != null) ...[
                    const SizedBox(height: 8),
                    Text(_problem!, style: text(18, weight: FontWeight.w700, color: p.ink)),
                  ],
                  const SizedBox(height: 14),
                  Field(
                    controller: _text,
                    label: 'The list',
                    hint: 'Vin, street thief, red hair\nKelsier, leads the crew',
                    lines: 6,
                    style: text(17, color: p.ink),
                    caps: TextCapitalization.none,
                  ),
                  if (_list.ties.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const Label('How they are connected'),
                    for (final t in _list.ties.take(5))
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(children: [
                          TieLine(tieTypeFor(t.label), width: 30),
                          const SizedBox(width: 10),
                          Expanded(child: Text(tieSentence(t.label, t.a, t.b), style: text(18, weight: FontWeight.w700, color: p.ink))),
                        ]),
                      ),
                    if (_list.ties.length > 5)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('and ${_list.ties.length - 5} more', style: text(18, color: p.ink)),
                      ),
                  ],
                ]),
              ),
            ),
            SaveBar(
              label: _list.people.isEmpty
                  ? 'Put them on the map'
                  : fresh.isEmpty
                      ? 'Open the map'
                      : 'Put ${peopleCount(fresh.length)} on the map',
              onTap: _list.people.isEmpty || given == null && title.isEmpty ? null : save,
            ),
          ]),
        ),
      ),
    );
  }
}

/// The first few of them, as they'll be drawn.
class _Crowd extends StatelessWidget {
  const _Crowd(this.people);
  final List<ListedPerson> people;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const size = 76.0, step = 52.0;
        final n = ((box.maxWidth - size) / step).floor() + 1;
        final some = people.take(n).toList();
        return SizedBox(
          height: size,
          child: Stack(children: [
            for (var i = some.length - 1; i >= 0; i--)
              Positioned(left: i * step, child: Face(buildLook(some[i].name, Kind.person, some[i].about, const {}), size: size)),
          ]),
        );
      });
}
