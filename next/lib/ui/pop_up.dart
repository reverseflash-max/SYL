// SYL's picture: a book lying open with its people standing up out of it.
// It is the icon, the opening screen and the empty shelf.

import 'package:material_ui/material_ui.dart';

import '../core/looks.dart';
import '../core/model.dart';
import 'face.dart';

const popUpGround = Color(0xFFF3B73E);

/// [unit] is how wide the open book is.
void paintPopUp(Canvas c, Offset middle, double unit) {
  c.save();
  c.translate(middle.dx, middle.dy);
  c.scale(unit / 100);
  void put(String name, String words, int cloth, int skin, double x, double y, double k) {
    c.save();
    c.translate(x, y);
    c.scale(k);
    c.drawPicture(lookPicture(
        buildLook(name, Kind.person, words, {'clothes': cloth, 'skin': skin}), Kind.person));
    c.restore();
  }

  Path cut(List<double> p) =>
      Path()..addPolygon([for (var i = 0; i < p.length; i += 2) Offset(p[i], p[i + 1])], true);

  // The pages behind them, then the people, then the pages in front.
  c.drawPath(cut([-49, 12, -1, 17, 1, 17, 49, 11, 51, 41, 1, 48, -1, 48, -51, 42]), Paint()..color = const Color(0xFF7E2A1C));
  c.drawPath(cut([-45, 9, -24, 4, 0, 13, 24, 3, 45, 8, 46, 36, 0, 43, -46, 37]), Paint()..color = const Color(0xFFD9D4C6));
  put('Gandalf', 'old wizard, long grey beard', 0, 0, -21, -8, .52);
  put('Alice', 'long black hair', 4, 3, 22, -5, .5);
  put('Vin', 'thief, red hair', 1, 1, 0, -2, .64);
  final page = Paint()..color = const Color(0xFFFBFAF5), shade = Paint()..color = const Color(0xFFE9E4D6);
  c.drawPath(cut([-46, 15, -23, 12, 0, 21, 0, 43, -22, 34, -47, 37]), page);
  c.drawPath(cut([46, 14, 22, 11, 0, 21, 0, 43, 23, 33, 47, 36]), shade);
  final line = Paint()..color = const Color(0xFFB9B2A0);
  for (var i = 0; i < 2; i++) {
    final y = i * 6.5;
    c.drawPath(cut([-40, 20 + y, -24, 18 + y, -7, 24.5 + y, -7, 26.3 + y, -24, 19.8 + y, -40, 21.8 + y]), line);
    c.drawPath(cut([40, 19 + y, 23, 17 + y, 7, 24 + y, 7, 25.8 + y, 23, 18.8 + y, 40, 20.8 + y]), line);
  }
  c.restore();
}

class PopUp extends StatelessWidget {
  const PopUp({super.key, required this.width});
  final double width;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: CustomPaint(size: Size(width, width * .92), painter: const _PopUpPainter()));
}

class _PopUpPainter extends CustomPainter {
  const _PopUpPainter();
  @override
  void paint(Canvas c, Size s) => paintPopUp(c, Offset(s.width / 2, s.height * .5), s.width * .96);
  @override
  bool shouldRepaint(_PopUpPainter o) => false;
}
