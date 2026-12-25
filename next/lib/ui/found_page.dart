// Names SYL found by itself: in a chapter you've finished, on a page you
// photographed, or in a passage you sent from another app.

import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';
import '../core/store.dart';
import 'face.dart';
import 'happened_page.dart' show KindButton;
import 'theme.dart';
import 'widgets.dart';

class FoundPage extends StatefulWidget {
  const FoundPage({super.key, required this.bookId, required this.found, required this.title, this.pickAll = false, this.on});
  final String bookId;
  final List<Newcomer> found;
  final String title;

  /// A single page names few people, so all of them start picked.
  final bool pickAll;

  /// Who was picked before the page was left.
  final Set<Newcomer>? on;
  @override
  State<FoundPage> createState() => _FoundPageState();
}

class _FoundPageState extends State<FoundPage> {
  late final _on = widget.on ?? {
    for (final n in widget.found)
      if (n.kind == Kind.person && (widget.pickAll || n.count >= 3)) n
  };
  late final _list = [
    ...widget.found.where((n) => n.kind == Kind.person),
    ...widget.found.where((n) => n.kind != Kind.person),
  ];

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final p = Paper.of(context);
    final b = store.lib.book(widget.bookId);
    if (b == null) return const SizedBox.shrink();
    return KeepsWords(
      typed: true,
      again: () => FoundPage(bookId: widget.bookId, found: widget.found, title: widget.title, pickAll: widget.pickAll, on: _on),
      child: Scaffold(
        body: SafeArea(
          child: Column(children: [
            PageTop(widget.title, close: true),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Tap anyone worth remembering.', style: text(19.5, color: p.ink)),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _list.length,
                itemBuilder: (_, i) => _row(_list[i], i, p),
              ),
            ),
            SaveBar(
              label: _on.isEmpty ? 'Pick someone' : 'Add ${_on.length} to the map',
              onTap: _on.isEmpty
                  ? null
                  : () {
                      store.addNewcomers(b, [for (final n in _list) if (_on.contains(n)) n]);
                      Navigator.pop(context, _on.length);
                    },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _row(Newcomer n, int i, Paper p) {
    final on = _on.contains(n);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        button: true,
        selected: on,
        child: Material(
          color: on ? p.field : Colors.transparent,
          shape: Cut(n.name.length + i, 4),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => on ? _on.remove(n) : _on.add(n)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 7, 10, 7),
              child: Row(children: [
                Opacity(opacity: on ? 1 : .5, child: Face(buildLook(n.name, n.kind, '', const {}), kind: n.kind, size: 58)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n.name, style: sign(22, color: p.ink)),
                    if (n.snippet.isNotEmpty)
                      Text(n.snippet, maxLines: 3, overflow: TextOverflow.ellipsis, style: text(16.5, color: p.ink, height: 1.2)),
                  ]),
                ),
                KindButton(n.kind, onTap: () => setState(() => n.kind = Kind.values[(n.kind.index + 1) % 3])),
                Icon(on ? Icons.check_box_sharp : Icons.check_box_outline_blank_sharp, color: p.ink, size: 28),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
