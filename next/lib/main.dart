import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/model.dart';
import 'core/sample.dart';
import 'core/store.dart';
import 'ui/shelf_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  // The web build is a preview: it opens on the sample library.
  if (kIsWeb && store.lib.books.isEmpty) {
    store.lib = sampleLibrary();
    final theme = Uri.base.queryParameters['theme'];
    if (theme == 'paper') store.lib.settings.theme = ThemeChoice.paper;
    if (theme == 'ink') store.lib.settings.theme = ThemeChoice.ink;
  }
  runApp(SylApp(store: store));
}

class SylApp extends StatelessWidget {
  const SylApp({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    return StoreScope(
      store: store,
      child: Builder(builder: (context) {
        final choice = StoreScope.of(context).lib.settings.theme;
        return MaterialApp(
          title: 'SYL',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(
              choice == ThemeChoice.ink ? Syl.inkTheme : Syl.paperTheme),
          darkTheme: buildTheme(
              choice == ThemeChoice.paper ? Syl.paperTheme : Syl.inkTheme),
          themeMode: switch (choice) {
            ThemeChoice.system => ThemeMode.system,
            ThemeChoice.ink => ThemeMode.dark,
            ThemeChoice.paper => ThemeMode.light,
          },
          builder: (context, child) {
            final s = Syl.of(context);
            SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: s.dark ? Brightness.light : Brightness.dark,
              systemNavigationBarColor: s.bg,
              systemNavigationBarIconBrightness:
                  s.dark ? Brightness.light : Brightness.dark,
            ));
            return child!;
          },
          home: const ShelfScreen(),
        );
      }),
    );
  }
}
