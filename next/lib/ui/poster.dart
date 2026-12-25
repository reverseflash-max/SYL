import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/cast.dart';
import '../core/model.dart';
import 'map_view.dart';
import 'theme.dart';
import 'widgets.dart';

/// The whole map on one tall sheet, with the title across the top.
Future<Uint8List> drawPoster(Cast cast, Paper paper) async {
  const w = 1440.0, h = 2560.0, top = 420.0;
  // Drawn at half size and doubled, so names come out in print proportions.
  const k = 2.0, vw = w / k, vh = (h - top - 120) / k;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..drawColor(paper.ground, BlendMode.src);
  Rect? r;
  for (final p in cast.people) {
    final x = Rect.fromCenter(center: Offset(p.x ?? 0, (p.y ?? 0) - 6), width: 190, height: 230);
    r = r?.expandToInclude(x) ?? x;
  }
  if (r != null) {
    c.save();
    c.translate(0, top);
    c.scale(k);
    c.clipRect(const Rect.fromLTWH(0, 0, vw, vh));
    MapPainter(everyone: true, cast: cast, paper: paper, center: r.center, zoom: min(vw / r.width, vh / r.height).clamp(.2, 1.6))
        .paint(c, const Size(vw, vh));
    c.restore();
  }
  void put(String s, TextStyle st, double y) {
    TextPainter(text: TextSpan(text: s, style: st), textDirection: TextDirection.ltr, maxLines: 2, ellipsis: '…')
      ..layout(maxWidth: w - 160)
      ..paint(c, Offset(80, y));
  }

  final long = cast.book.title.length > 20;
  put(cast.book.title, sign(long ? 122 : 170, color: paper.ink, height: .95), long ? 80 : 130);
  final n = cast.people.where((p) => p.kind == Kind.person).length;
  put('${peopleCount(n)}${cast.book.isFinished ? '' : ', up to chapter ${cast.book.now}'}',
      text(52, weight: FontWeight.w700, color: paper.ink), 335);
  put('Mapped with SYL', text(38, weight: FontWeight.w700, color: paper.ink), h - 92);
  final img = await rec.endRecording().toImage(w.round(), h.round());
  return (await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

Future<void> sharePng(BuildContext context, Uint8List png, String name) async {
  if (kIsWeb) return showSlip(context, 'Sharing works in the phone app.');
  try {
    final f = File('${(await getTemporaryDirectory()).path}/$name.png');
    await f.writeAsBytes(png);
    await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'image/png')]));
  } catch (_) {
    if (context.mounted) showSlip(context, "Couldn't share the picture.");
  }
}

Future<void> sharePoster(BuildContext context, Cast cast, Paper paper) async {
  final png = await drawPoster(cast, paper);
  if (context.mounted) await sharePng(context, png, 'syl-map');
}
