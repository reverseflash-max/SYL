import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'core/cast_list.dart';
import 'core/model.dart';
import 'core/store.dart';
import 'ui/book_screen.dart';
import 'ui/list_page.dart';
import 'ui/open_book.dart';
import 'ui/shelf_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  if (kIsWeb && Uri.base.queryParameters['dark'] == '1') store.lib.settings.dark = Dark.always;
  runApp(SylApp(store: store));
}

class SylApp extends StatefulWidget {
  const SylApp({super.key, required this.store});
  final Store store;
  @override
  State<SylApp> createState() => _SylAppState();
}

class _SylAppState extends State<SylApp> {
  static const _share = MethodChannel('syl/share');
  final _slips = SlipKeeper();
  final _nav = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    if (kIsWeb) return;
    // Text sent from another app: a name, or a whole passage.
    _share.setMethodCallHandler((c) async {
      if (c.method == 'text') _shared(c.arguments as String?);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        _shared(await _share.invokeMethod<String>('take'));
      } on MissingPluginException {
        // Not on a phone.
      } on PlatformException {
        // Nothing was sent.
      }
    });
  }

  void _shared(String? s) {
    if (s == null || s.trim().isEmpty) return;
    if (readCastList(s).convincing) {
      _list(s);
      return;
    }
    final open = widget.store.shelf.where((b) => !b.isFinished);
    // Your own book first; a sample only if that's all there is.
    final b = open.where((b) => !b.sample).firstOrNull ?? open.firstOrNull;
    if (b == null) return;
    _nav.currentState
      ?..popUntil((r) => r.isFirst)
      ..push(MaterialPageRoute<void>(builder: (_) => BookScreen(bookId: b.id, shared: s)));
  }

  /// A whole list of characters goes to its own page, whatever is open.
  Future<void> _list(String s) async {
    final nav = _nav.currentState;
    if (nav == null) return;
    nav.popUntil((r) => r.isFirst);
    final id = await openPage<String>(nav.overlay!.context, widget.store.freeHue, ListPage(text: s));
    if (id != null && nav.mounted) nav.push(MaterialPageRoute<void>(builder: (_) => BookScreen(bookId: id)));
  }

  @override
  Widget build(BuildContext context) => StoreScope(
        store: widget.store,
        child: Builder(
          builder: (context) => MaterialApp(
            title: 'SYL',
            navigatorKey: _nav,
            navigatorObservers: [_slips],
            debugShowCheckedModeBanner: false,
            theme: ThemeData(brightness: Brightness.light, fontFamily: 'Alegreya'),
            darkTheme: ThemeData(brightness: Brightness.dark, fontFamily: 'Alegreya'),
            themeMode: switch (StoreScope.of(context).lib.settings.dark) {
              Dark.auto => ThemeMode.system,
              Dark.always => ThemeMode.dark,
              Dark.never => ThemeMode.light,
            },
            builder: (context, child) {
              final icons = Theme.of(context).brightness == Brightness.dark ? Brightness.light : Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness: icons,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness: icons,
                ),
                child: OnPaper(hue: shelfHue, child: SteadyHand(turned: _slips.turns, child: child!)),
              );
            },
            home: const Opening(child: ShelfScreen()),
          ),
        ),
      );
}
