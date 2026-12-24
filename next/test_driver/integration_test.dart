import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() => integrationDriver(onScreenshot: (name, bytes, [args]) async {
      await (File('build/phone/$name.png')..createSync(recursive: true)).writeAsBytes(bytes);
      return true;
    });
