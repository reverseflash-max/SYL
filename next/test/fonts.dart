import 'dart:io';

import 'package:flutter/services.dart';

/// Widget tests draw text in a placeholder font unless the real ones are
/// loaded. Load them, so layout is checked with the fonts the app ships.
Future<void> loadAppFonts() async {
  Future<ByteData> read(String p) async =>
      ByteData.sublistView(Uint8List.fromList(await File(p).readAsBytes()));
  final fraunces = FontLoader('Fraunces')
    ..addFont(read('assets/fonts/Fraunces.ttf'))
    ..addFont(read('assets/fonts/Fraunces-Italic.ttf'));
  final inter = FontLoader('Inter')..addFont(read('assets/fonts/Inter.ttf'));
  await Future.wait([fraunces.load(), inter.load()]);
}
