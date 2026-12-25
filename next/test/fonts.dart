import 'dart:io';

import 'package:flutter/services.dart';

/// Widget tests draw text in a placeholder font unless the real ones are
/// loaded.
Future<void> loadAppFonts() async {
  Future<ByteData> read(String p) async =>
      ByteData.sublistView(Uint8List.fromList(await File(p).readAsBytes()));
  final a = FontLoader('Londrina')
    ..addFont(read('assets/fonts/LondrinaSolid-Regular.ttf'))
    ..addFont(read('assets/fonts/LondrinaSolid-Black.ttf'));
  final b = FontLoader('Alegreya');
  for (final w in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
    b.addFont(read('assets/fonts/AlegreyaSans-$w.ttf'));
  }
  await Future.wait([a.load(), b.load()]);
}
