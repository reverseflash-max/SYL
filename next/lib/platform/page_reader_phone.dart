import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

bool get canReadPages => Platform.isAndroid || Platform.isIOS;

/// Reads the text off a photo, on the phone. The photo goes nowhere.
Future<String> readPage(String path) async {
  final reader = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final r = await reader.processImage(InputImage.fromFilePath(path));
    // Lines come in blocks. A word broken over two lines is joined again.
    return [
      for (final b in r.blocks)
        b.lines.map((l) => l.text).join('\n').replaceAll(RegExp(r'(?<=\p{Ll})-\n(?=\p{Ll})', unicode: true), '')
    ].join('\n\n');
  } finally {
    await reader.close();
    // The picker hands over a copy in the app's cache. It isn't needed again.
    try {
      await File(path).delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}
