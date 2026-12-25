// A book is its map. Everything else opens on top of it.

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/cast.dart';
import '../core/model.dart';
import '../core/store.dart';
import 'add_person_page.dart';
import 'ask_sheet.dart';
import 'book_page.dart';
import 'chapter_sheet.dart';
import 'faces_page.dart';
import 'find_page.dart';
import 'found_page.dart';
import 'happened_page.dart';
import 'list_page.dart';
import 'map_view.dart';
import 'person_panel.dart';
import 'poster.dart';
import 'story_page.dart';
import 'theme.dart';
import 'tie_sheet.dart';
import 'widgets.dart';

class BookScreen extends StatefulWidget {
  const BookScreen({super.key, required this.bookId, this.shared, this.focus});
  final String bookId;

  /// Text sent here from another app.
  final String? shared;
  final String? focus;
  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  final _map = GlobalKey<MapViewState>();
  late String? _focus = widget.focus;

  /// Picking who this person is connected to.
  String? _linking;

  /// Looking back at the map as it stood after this chapter.
  int? _asOf;
  Timer? _play;

  Store get _store => StoreScope.read(context);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final b = _store.lib.book(widget.bookId);
      if (b == null) return;
      _store.opened(b);
      final s = widget.shared?.trim();
      if (s == null || s.isEmpty) return;
      if (s.split(RegExp(r'\s+')).length <= 4) {
        _someoneNew(b, name: s);
      } else {
        _found(b, _store.newcomersIn(b, s), 'In what you sent', all: true);
      }
    });
  }

  @override
  void dispose() {
    _play?.cancel();
    super.dispose();
  }

  void _focusOn(String? id) => setState(() => _focus = id);

  void _now() {
    _play?.cancel();
    setState(() {
      _play = null;
      _asOf = null;
    });
  }

  Future<void> _someoneNew(Book b, {String? name, String? tieTo}) async {
    final r = await openPage<Object>(context, b.hue, AddPersonPage(bookId: b.id, name: name, tieTo: tieTo));
    if (!mounted) return;
    if (r is List<Newcomer>) return _found(b, r, 'On that page', all: true);
    if (r is String) {
      _now();
      _focusOn(r);
    }
  }

  Future<void> _happened(Book b, {String? about}) async {
    final r = await openPage<List<String>>(context, b.hue, HappenedPage(bookId: b.id, about: about));
    if (!mounted || r == null) return;
    _now();
    if (r.isNotEmpty) _focusOn(r.first);
  }

  Future<void> _found(Book b, List<Newcomer> list, String title, {bool all = false}) async {
    if (list.isEmpty) return showSlip(context, 'No new names there.');
    final n = await openPage<int>(context, b.hue, FoundPage(bookId: b.id, found: list, title: title, pickAll: all));
    if (!mounted || n == null || n == 0) return;
    _focusOn(null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _map.currentState?.fit());
    showSlip(context, '${peopleCount(n)} added.', onUndo: _store.undo);
  }

  Future<void> _chapter(Book b) async {
    final from = b.chapter, was = b.isFinished;
    final r = await openSheet<ChapterChoice>(context, ChapterSheet(bookId: b.id));
    if (!mounted || r == null) return;
    if (r == ChapterChoice.lookBack) return _lookBack(b);
    // Undoing puts back a fresh copy of everything, so look the book up again.
    b = _store.lib.book(widget.bookId) ?? b;
    if (b.isFinished && !was) return showSlip(context, '${b.title} is finished.', onUndo: _store.undo);
    if (b.chapter < from) {
      final later = _store.cast(b).people.length - _store.cast(b, asOf: b.now).people.length;
      if (later == 0) return showSlip(context, b.chapter == 0 ? 'Back to the beginning.' : 'Back to chapter ${b.chapter}.', onUndo: _store.undo);
      return showSlip(context, 'You met ${peopleCount(later)} after chapter ${b.now}. They stay on your map.',
          action: 'See it as it was', onUndo: () => _lookBack(b, b.now));
    }
    if (b.chapter == from) return;
    if (!b.hasText) return showSlip(context, 'Chapter ${b.chapter} is read.', onUndo: _store.undo);
    final one = from + 1 == b.chapter;
    final list = await _store.newcomers(b, from: from + 1, upTo: b.chapter);
    if (!mounted) return;
    if (list.isEmpty) {
      showSlip(context, 'Nobody new in ${one ? 'chapter ${b.chapter}' : 'those chapters'}.', onUndo: _store.undo);
    } else {
      await _found(b, list, one ? 'New in chapter ${b.chapter}' : 'New since chapter $from');
    }
  }

  void _lookBack(Book b, [int? at]) {
    setState(() {
      _focus = null;
      _asOf = at ?? _store.cast(b).lastChapter.clamp(1, 9999);
    });
  }

  Future<void> _story(Book b) async {
    final r = await openPage<Object>(context, b.hue, StoryPage(bookId: b.id));
    if (!mounted) return;
    if (r is int) return _lookBack(b, r);
    if (r is String) {
      _now();
      _focusOn(r);
    }
  }

  Future<void> _connect(Book b, Person a, Person c) async {
    setState(() => _linking = null);
    final done = await openSheet<bool>(context, TieSheet(bookId: b.id, a: a.id, b: c.id));
    if (done == true && mounted) _focusOn(a.id);
  }

  void _playBack(int last) {
    if (_play != null) {
      _play!.cancel();
      setState(() => _play = null);
      return;
    }
    setState(() {
      if ((_asOf ?? 0) >= last) _asOf = 1;
      _play = Timer.periodic(const Duration(milliseconds: 1100), (t) {
        if (_asOf == null || _asOf! >= last) {
          t.cancel();
          setState(() => _play = null);
        } else {
          setState(() => _asOf = _asOf! + 1);
        }
      });
    });
  }

  Future<void> _more(Book b, Cast cast) async {
    final pick = await openSheet<String>(
      context,
      SheetMenu([
        ('happened', Icons.edit_sharp, 'Something happened'),
        ('list', Icons.playlist_add_sharp, 'Bring in a list of characters'),
        if (cast.people.isNotEmpty) ('back', Icons.history_sharp, 'Look back through the chapters'),
        if (cast.people.length > 1) ('poster', Icons.ios_share_sharp, 'Share the map as a poster'),
        if (cast.people.length > 2) ('tidy', Icons.auto_fix_high_sharp, 'Tidy the map'),
        if (_store.lib.settings.aiReady) ('ask', Icons.question_answer_sharp, 'Ask about the story'),
        ('faces', Icons.face_sharp, 'How faces are drawn'),
        ('book', Icons.menu_book_sharp, 'Book details'),
      ]),
    );
    if (!mounted || pick == null) return;
    switch (pick) {
      case 'happened':
        _happened(b);
      case 'list':
        final id = await openPage<String>(context, b.hue, ListPage(bookId: b.id));
        if (id != null) WidgetsBinding.instance.addPostFrameCallback((_) => _map.currentState?.fit());
      case 'back':
        _lookBack(b);
      case 'poster':
        sharePoster(context, cast, Paper(b.hue, dark: Theme.of(context).brightness == Brightness.dark));
      case 'tidy':
        _store.tidy(b);
        WidgetsBinding.instance.addPostFrameCallback((_) => _map.currentState?.fit());
        showSlip(context, 'Everyone has a new place.', onUndo: _store.undo);
      case 'ask':
        openSheet<void>(context, AskSheet(bookId: b.id));
      case 'faces':
        openPage<void>(context, b.hue, const FacesPage());
      case 'book':
        openPage<Object>(context, b.hue, BookPage(bookId: b.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = StoreScope.of(context).lib.book(widget.bookId);
    if (b == null) {
      // Undone, or deleted from another page: there is nothing to show here.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final route = mounted ? ModalRoute.of(context) : null;
        if (route != null && route.isCurrent) Navigator.of(context).pop();
      });
      return const SizedBox.shrink();
    }
    return OnPaper(hue: b.hue, child: Builder(builder: (context) => _screen(context, b)));
  }

  Widget _screen(BuildContext context, Book b) {
    final p = Paper.of(context);
    final cast = _store.cast(b, asOf: _asOf);
    final focus = _focus == null ? null : cast.person(_focus!);
    final linking = _linking == null ? null : cast.person(_linking!);
    final media = MediaQuery.of(context);
    final panel = focus != null && linking == null;

    return PopScope(
      canPop: focus == null && _asOf == null && linking == null,
      onPopInvokedWithResult: (did, _) {
        if (did) return;
        if (_linking != null) {
          setState(() => _linking = null);
        } else if (focus != null) {
          _focusOn(null);
        } else {
          _now();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(children: [
          Positioned.fill(
            child: Semantics(
              label: 'Map of ${peopleCount(cast.people.length)}. Find someone gives you a list.',
              child: MapView(
                key: _map,
                cast: cast,
                focus: linking?.id ?? focus?.id,
                insets: EdgeInsets.only(
                  top: media.padding.top + 60,
                  bottom: panel ? media.size.height * .44 : (_asOf != null ? 128 : 88) + media.padding.bottom,
                ),
                onPerson: (x) {
                  hideSlip();
                  if (linking == null) {
                    _focusOn(x.id == _focus ? null : x.id);
                  } else if (x.id != linking.id) {
                    _connect(b, linking, x);
                  }
                },
                onEmpty: () => linking != null ? setState(() => _linking = null) : _focusOn(null),
                onMoved: _asOf != null
                    ? null
                    : (x, dx, dy) {
                        _store.move(x, dx, dy);
                        showSlip(context, '${cast.short(x)} has moved.', onUndo: _store.undo);
                      },
              ),
            ),
          ),
          if (_store.cast(b).people.isEmpty) const _Empty(),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: ColoredBox(
              color: linking != null ? p.ink : p.ground,
              child: SafeArea(
                bottom: false,
                child: linking != null
                    ? _LinkBar(
                        name: cast.short(linking),
                        onCancel: () => setState(() => _linking = null),
                        onNew: () {
                          setState(() => _linking = null);
                          _someoneNew(b, tieTo: linking.id);
                        },
                      )
                    : PageTop(b.title, actions: [
                        IconButton(
                          tooltip: 'The story so far',
                          icon: Icon(Icons.toc_sharp, color: p.ink, size: 29),
                          onPressed: () => _story(b),
                        ),
                        if (cast.people.isNotEmpty)
                          IconButton(
                            tooltip: 'Find someone',
                            icon: Icon(Icons.search_sharp, color: p.ink, size: 27),
                            onPressed: () async {
                              final id = await openPage<String>(context, b.hue, FindPage(bookId: b.id, asOf: _asOf));
                              if (id != null && mounted) _focusOn(id);
                            },
                          ),
                        IconButton(
                          tooltip: 'More',
                          icon: Icon(Icons.more_vert_sharp, color: p.ink, size: 27),
                          onPressed: () => _more(b, cast),
                        ),
                      ]),
              ),
            ),
          ),
          if (_asOf != null && !panel)
            Positioned(left: 0, right: 0, bottom: 0, child: _backBar(context, _store.cast(b).lastChapter))
          else if (!panel && linking == null)
            Positioned(left: 0, right: 0, bottom: 0, child: _bar(context, b)),
          if (panel)
            PersonPanel(
              key: ValueKey(focus.id),
              cast: cast,
              person: focus,
              past: _asOf != null,
              onClose: () => _focusOn(null),
              onOther: _focusOn,
              onConnect: () {
                setState(() => _linking = focus.id);
                // Everybody has to be in reach to be tapped.
                WidgetsBinding.instance.addPostFrameCallback((_) => _map.currentState?.fit());
              },
              onNote: () => _happened(b, about: focus.id),
            ),
        ]),
      ),
    );
  }

  Widget _bar(BuildContext context, Book b) {
    final p = Paper.of(context);
    final media = MediaQuery.of(context);
    // Room for three buttons, on a narrow phone or with large text too.
    final scale = media.textScaler.scale(1).clamp(1.0, 1.25);
    final tight = media.size.width / scale < 350;
    return SafeArea(
      top: false,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.25,
        child: Narrow(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 6, 12, 12),
            child: Row(children: [
            Slab('${tight ? 'Ch.' : 'Chapter'} ${b.now}',
                semantics: 'You are on chapter ${b.now}. Change', height: 62, size: 20, color: p.field, shape: const Ribbon(), onTap: () => _chapter(b)),
            const SizedBox(width: 8),
            Expanded(
              child: Slab('Someone new',
                  icon: tight ? null : Icons.person_add_alt_1_sharp, strong: true, height: 62, size: tight ? 21 : 23, onTap: () => _someoneNew(b)),
            ),
            const SizedBox(width: 8),
            Slab('', icon: Icons.edit_sharp, semantics: 'Something happened', height: 62, size: 23, color: p.field, onTap: () => _happened(b)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _backBar(BuildContext context, int last) {
    final p = Paper.of(context);
    final n = last < 1 ? 1 : last;
    final at = _asOf!.clamp(1, n);
    return ColoredBox(
      color: p.ink,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(child: Text('After chapter $at', style: sign(26, color: p.ground))),
              TextButton(onPressed: _now, child: Text('Back to now', style: sign(20, color: p.ground))),
            ]),
            Row(children: [
              IconButton(
                tooltip: _play == null ? 'Play the story' : 'Pause',
                iconSize: 34,
                icon: Icon(_play == null ? Icons.play_arrow_sharp : Icons.pause_sharp, color: p.ground),
                onPressed: n < 2 ? null : () => _playBack(n),
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 8,
                    activeTrackColor: p.ground,
                    inactiveTrackColor: p.ground.withValues(alpha: .3),
                    thumbColor: p.ground,
                    overlayColor: p.ground.withValues(alpha: .12),
                    trackShape: const RectangularSliderTrackShape(),
                    tickMarkShape: SliderTickMarkShape.noTickMark,
                  ),
                  child: Slider(
                    value: at.toDouble(),
                    min: 1,
                    max: n < 2 ? 2 : n.toDouble(),
                    divisions: n < 2 ? 1 : n - 1,
                    semanticFormatterCallback: (v) => 'Chapter ${v.round()}',
                    onChanged: (v) {
                      _play?.cancel();
                      setState(() {
                        _play = null;
                        _asOf = v.round().clamp(1, n);
                      });
                    },
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _LinkBar extends StatelessWidget {
  const _LinkBar({required this.name, required this.onCancel, required this.onNew});
  final String name;
  final VoidCallback onCancel, onNew;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 12, 8),
      child: Row(children: [
        IconButton(tooltip: 'Cancel', onPressed: onCancel, icon: Icon(Icons.close_sharp, color: p.ground)),
        Expanded(child: Text('Tap who $name is connected to', style: sign(21, color: p.ground))),
        const SizedBox(width: 8),
        Slab('Not here yet', size: 18, height: 46, color: p.ground, ink: p.ink, onTap: onNew),
      ]),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, -.12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 34),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CustomPaint(size: const Size(210, 116), painter: _Blanks(p.land)),
            const SizedBox(height: 14),
            Text('Who have you met so far?', textAlign: TextAlign.center, style: sign(34, color: p.ink)),
            const SizedBox(height: 8),
            Text('Add the first person. They get a face and a place on this map.',
                textAlign: TextAlign.center, style: text(19, color: p.ink)),
          ]),
        ),
      ),
    );
  }
}

/// Three blank paper people, waiting.
class _Blanks extends CustomPainter {
  _Blanks(this.color);
  final Color color;
  static const _head = [
    Offset(-12, -30), Offset(4, -33), Offset(17, -26), Offset(24, -10), Offset(20, 10), //
    Offset(9, 26), Offset(-8, 27), Offset(-20, 12), Offset(-24, -10),
  ];
  static const _body = [
    Offset(-40, 50), Offset(-34, 36), Offset(-11, 28), Offset(11, 28), Offset(34, 35), Offset(40, 50), //
  ];
  @override
  void paint(Canvas c, Size s) {
    for (final (x, k) in const [(-66.0, .82), (66.0, .82), (0.0, 1.05)]) {
      c.save();
      c.translate(s.width / 2 + x, s.height - 50 * k);
      c.scale(k);
      c.drawPath(Path()..addPolygon(_head, true)..addPolygon(_body, true), Paint()..color = color);
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_Blanks o) => o.color != color;
}

class SheetMenu extends StatelessWidget {
  const SheetMenu(this.items, {super.key});
  final List<(String, IconData, String)> items;
  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final i in items)
            InkWell(
              onTap: () => Navigator.pop(context, i.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 15),
                child: Row(children: [
                  Icon(i.$2, color: p.ink, size: 26),
                  const SizedBox(width: 18),
                  Expanded(child: Text(i.$3, style: text(20, weight: FontWeight.w700, color: p.ink))),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
