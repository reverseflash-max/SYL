// The book's own text: an EPUB or a plain text file, split into chapters.
//
// The text itself is not kept. Each chapter is boiled down to the names in
// it, and SYL only opens the chapters you've finished.

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'names.dart';

class BookText {
  BookText({this.title = '', this.author = '', required this.chapters});
  final String title, author;
  final List<String> chapters;
}

class BookTextError implements Exception {
  BookTextError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What SYL keeps: names per chapter.
class BookIndex {
  BookIndex(this.chapters);
  final List<Scan> chapters;

  factory BookIndex.build(BookText t) {
    final h = Habits();
    for (final c in t.chapters) {
      h.learn(c);
    }
    return BookIndex([for (final c in t.chapters) scanText(c, habits: h)]);
  }

  /// Everyone met in chapters [from]..[to], counted from 1.
  List<Found> met(int from, int to) =>
      gather(chapters.take(to.clamp(0, chapters.length)).skip((from - 1).clamp(0, chapters.length)));

  String toJson() => jsonEncode([for (final c in chapters) c.toJson()]);
  factory BookIndex.fromJson(String s) => BookIndex([
        for (final c in jsonDecode(s) as List) Scan.fromJson((c as Map).cast<String, Object?>())
      ]);
}

BookText readBook(Uint8List bytes, String fileName) {
  if (bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B) return _epub(bytes);
  if (bytes.length > 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
    return _plain(utf8.decode(const GZipDecoder().decodeBytes(bytes), allowMalformed: true), fileName);
  }
  if (bytes.length > 4 && ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == '%PDF') {
    throw BookTextError("SYL can't read PDFs yet. An EPUB or a text file works.");
  }
  if (RegExp(r'\.(mobi|azw3?|kfx)$', caseSensitive: false).hasMatch(fileName)) {
    throw BookTextError("Kindle files are locked. An EPUB or a text file works, or use a photo of the page.");
  }
  return _plain(utf8.decode(bytes, allowMalformed: true), fileName);
}

final _heading = RegExp(
    r'^[ \t]*((?:chapter|ch\.)\s+(?:\d+|[ivxlc]+|[a-z\-]+)\b.{0,60})[ \t]*$',
    caseSensitive: false, multiLine: true);

BookText _plain(String text, String fileName) {
  text = text.replaceAll('\r\n', '\n');
  final heads = _heading.allMatches(text).toList();
  var chapters = <String>[];
  if (heads.length >= 2) {
    for (var i = 0; i < heads.length; i++) {
      final end = i + 1 < heads.length ? heads[i + 1].start : text.length;
      final body = text.substring(heads[i].end, end);
      // A table of contents looks like headings with nothing between them.
      if (body.trim().length > 400) chapters.add(body);
    }
  }
  if (chapters.isEmpty) {
    if (text.trim().length < 400) throw BookTextError("That file doesn't have a book's worth of text in it.");
    chapters = [text];
  }
  final name = fileName.replaceAll(RegExp(r'\.\w+$'), '').replaceAll(RegExp(r'[_\-]+'), ' ').trim();
  return BookText(title: name, chapters: chapters);
}

String _entities(String s) => s
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&rsquo;', '’')
    .replaceAll('&lsquo;', '‘')
    .replaceAll('&rdquo;', '”')
    .replaceAll('&ldquo;', '“')
    .replaceAll('&mdash;', '—')
    .replaceAll('&ndash;', '–')
    .replaceAll('&hellip;', '…')
    .replaceAllMapped(RegExp(r'&#(x?)([0-9a-fA-F]+);'), (m) {
      final n = int.tryParse(m.group(2)!, radix: m.group(1)!.isEmpty ? 10 : 16);
      return n == null || n > 0x10ffff ? '' : String.fromCharCode(n);
    })
    .replaceAll('&amp;', '&');

String htmlToText(String html) {
  var s = html.replaceAll(RegExp(r'<(head|script|style)\b.*?</\1>', dotAll: true, caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'<(?:sup|sub)\b.*?</(?:sup|sub)>', dotAll: true, caseSensitive: false), '');
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  s = s.replaceAll(RegExp(r'</(?:p|div|h[1-6]|li|blockquote|section|tr)>|<br\s*/?>', caseSensitive: false), '\n\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  return _entities(s).split('\n').map((l) => l.trim()).join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}

String _join(String dir, String href) {
  final parts = [...dir.split('/').where((p) => p.isNotEmpty)];
  for (final p in Uri.decodeFull(href.split('#').first).split('/')) {
    if (p == '..') {
      if (parts.isNotEmpty) parts.removeLast();
    } else if (p != '.' && p.isNotEmpty) {
      parts.add(p);
    }
  }
  return parts.join('/');
}

BookText _epub(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw BookTextError("That file is damaged, so SYL can't open it.");
  }
  final files = {for (final f in zip.files) if (f.isFile) f.name: f};
  String? read(String name) {
    final f = files[name] ??
        files.entries.where((e) => e.key.toLowerCase() == name.toLowerCase()).firstOrNull?.value;
    return f == null ? null : utf8.decode(f.readBytes() ?? Uint8List(0), allowMalformed: true);
  }

  if (files.containsKey('META-INF/encryption.xml') &&
      (read('META-INF/encryption.xml')!.contains('xmlenc#aes') || files.containsKey('META-INF/rights.xml'))) {
    throw BookTextError('This EPUB is copy-protected, so SYL can\'t read it. A photo of the page works.');
  }
  final container = read('META-INF/container.xml') ?? '';
  final opfPath = RegExp(r'full-path="([^"]+)"').firstMatch(container)?.group(1) ??
      files.keys.where((k) => k.endsWith('.opf')).firstOrNull;
  final opf = opfPath == null ? null : read(opfPath);
  if (opf == null) throw BookTextError("That doesn't look like an EPUB.");
  final dir = opfPath!.contains('/') ? opfPath.substring(0, opfPath.lastIndexOf('/')) : '';
  String meta(String tag) => _entities(
      RegExp('<dc:$tag[^>]*>(.*?)</dc:$tag>', dotAll: true).firstMatch(opf)?.group(1)?.replaceAll(RegExp(r'<[^>]+>'), '').trim() ?? '');

  final manifest = <String, String>{};
  for (final m in RegExp(r'<(?:opf:)?item\b[^>]*>').allMatches(opf)) {
    final tag = m.group(0)!;
    final id = RegExp(r'\bid="([^"]+)"').firstMatch(tag)?.group(1);
    final href = RegExp(r'\bhref="([^"]+)"').firstMatch(tag)?.group(1);
    if (id != null && href != null) manifest[id] = _join(dir, href);
  }
  final sections = <({String title, String text})>[];
  for (final m in RegExp(r'<(?:opf:)?itemref\b[^>]*\bidref="([^"]+)"').allMatches(opf)) {
    final path = manifest[m.group(1)];
    final html = path == null ? null : read(path);
    if (html == null) continue;
    // Some books put many chapters in one file: split at headings.
    final cuts = RegExp(r'<h[1-3]\b', caseSensitive: false).allMatches(html).map((x) => x.start).toList();
    final pieces = <String>[];
    var at = 0;
    for (final c in cuts) {
      if (c > at) pieces.add(html.substring(at, c));
      at = c;
    }
    pieces.add(html.substring(at));
    for (final p in pieces) {
      final h = RegExp(r'^<h[1-3]\b.*?</h[1-3]>', dotAll: true, caseSensitive: false).firstMatch(p)?.group(0);
      final text = htmlToText(p);
      if (text.isEmpty) continue;
      sections.add((title: h == null ? '' : htmlToText(h).replaceAll('\n', ' ').trim(), text: text));
    }
  }
  final chapters = groupChapters(sections);
  if (chapters.isEmpty) throw BookTextError("SYL couldn't find any chapters in that file.");
  return BookText(title: meta('title'), author: meta('creator'), chapters: chapters);
}

final _front = RegExp(
    r'^(?:contents|table of contents|copyright|dedication|acknowledg|about the|also by|title page|cover|praise|index|notes?|bibliography|appendix|glossary|ars arcanum|maps?|excerpt|preview|credits|newsletter|by the same|other books|the full project gutenberg|colophon|imprint)',
    caseSensitive: false);
final _chapterish = RegExp(
    r'^(?:chapter\b|\d{1,3}\b|[ivxlc]{1,7}\b\.?(?:\s|$)|(?:one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve|thirteen|fourteen|fifteen|sixteen|seventeen|eighteen|nineteen|twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)\b)',
    caseSensitive: false);
final _extraPart = RegExp(r'^(?:prologue|preface|introduction|interlude|foreword|part\b|book\b|prelude)', caseSensitive: false);

/// Decides which sections are chapters. When a book numbers its chapters,
/// only those count, so "chapter 12" here is the 12 printed on the page; a
/// prologue or interlude is read together with the chapter after it.
List<String> groupChapters(List<({String title, String text})> sections) {
  final numbered = sections.where((s) => _chapterish.hasMatch(s.title) && s.text.length > 200).length;
  final out = <String>[];
  var carry = '';
  for (final s in sections) {
    if (_front.hasMatch(s.title)) continue;
    final starts = numbered >= 3
        ? _chapterish.hasMatch(s.title)
        : s.title.isNotEmpty && !_extraPart.hasMatch(s.title) && s.text.length > 400 ||
            s.title.isEmpty && s.text.length > 2500;
    if (starts) {
      out.add(carry.isEmpty ? s.text : '$carry\n\n${s.text}');
      carry = '';
    } else if (_extraPart.hasMatch(s.title) || out.isEmpty) {
      // Front matter before chapter 1 is only kept if it is the story.
      if (_extraPart.hasMatch(s.title)) carry = carry.isEmpty ? s.text : '$carry\n\n${s.text}';
    } else {
      out[out.length - 1] = '${out.last}\n\n${s.text}';
    }
  }
  if (carry.isNotEmpty && out.isNotEmpty) out[out.length - 1] = '${out.last}\n\n$carry';
  return out;
}
