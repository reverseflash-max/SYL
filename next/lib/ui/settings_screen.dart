import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/ai.dart';
import '../core/model.dart';
import '../core/store.dart';
import 'faces_page.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _url = TextEditingController(), _key = TextEditingController(), _model = TextEditingController();
  bool _ready = false;
  String? _test;
  bool _online = false, _all = false;
  static const _router = 'https://openrouter.ai/api/v1';

  void _runs(bool online) {
    if (online == _online) return;
    setState(() {
      _online = online;
      _test = null;
      // Neither side's address makes sense on the other.
      _url.text = online ? _router : '';
      _model.clear();
    });
    _saveAi('');
  }

  Store get store => StoreScope.read(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    final s = store.lib.settings;
    _url.text = s.aiUrl;
    _key.text = s.aiKey;
    _model.text = s.aiModel;
    _online = s.aiUrl.startsWith('https://');
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  void _saveAi(String _) => store.updateSettings((s) => s
    ..aiUrl = _url.text.trim()
    ..aiKey = _key.text.trim()
    ..aiModel = _model.text.trim());

  Future<void> _tryIt() async {
    setState(() => _test = 'Trying…');
    String said;
    try {
      final u = chatUri(_url.text);
      final res = await http.get(u.replace(path: u.path.replaceFirst('/chat/completions', '/models')), headers: {
        if (_key.text.trim().isNotEmpty) 'Authorization': 'Bearer ${_key.text.trim()}',
      }).timeout(const Duration(seconds: 8));
      said = res.statusCode == 200 ? 'It works.' : 'The server answered ${res.statusCode}.';
    } catch (_) {
      said = "Couldn't reach it. Is it running, and on this Wi-Fi?";
    }
    if (mounted) setState(() => _test = said);
  }

  Future<void> _export() async {
    if (kIsWeb) return showSlip(context, 'Backups work in the phone app.');
    try {
      final day = DateTime.now().toIso8601String().substring(0, 10);
      final f = File('${(await getTemporaryDirectory()).path}/syl-$day.json');
      await f.writeAsString(store.exportJson());
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'application/json')]));
    } catch (_) {
      if (mounted) showSlip(context, "Couldn't make the backup.");
    }
  }

  Future<void> _import() async {
    try {
      final picked = await FilePicker.pickFiles();
      if (picked.isEmpty) return;
      final n = store.importJson(utf8.decode(await picked.first.readAsBytes()));
      if (!mounted) return;
      showSlip(context, n == 0 ? 'Nothing new in that backup.' : 'Added what was new.', onUndo: n == 0 ? null : store.undo);
    } catch (_) {
      if (mounted) showSlip(context, "That file isn't a SYL backup.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final live = StoreScope.of(context);
    final st = live.lib.settings;
    Widget head(String s) => Padding(
          padding: const EdgeInsets.only(top: 30, bottom: 6),
          child: Semantics(header: true, child: Text(s, style: sign(27, color: p.ink))),
        );
    Widget say(String s) =>
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(s, style: text(18.5, color: p.ink)));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          const PageTop('Settings'),
          Expanded(
            child: Narrow(
              fill: true,
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 0, 18, 60), children: [
                head('Night'),
                say('Every book keeps its own colour. At night the same colours go dark.'),
                Wrap(spacing: 7, runSpacing: 7, children: [
                  for (final d in Dark.values)
                    Pick(const ['Like the phone', 'Always dark', 'Always light'][d.index],
                        on: st.dark == d, onTap: () => store.updateSettings((s) => s.dark = d)),
                ]),
                head('Your maps'),
                say('Everything is kept in one file on this phone. A backup has all your people and notes, but not the book files you added.'),
                Row(children: [
                  Expanded(child: Slab('Back up', strong: true, onTap: _export)),
                  const SizedBox(width: 8),
                  Expanded(child: Slab('Open a backup', onTap: _import)),
                ]),
                head('Sample books'),
                say('Six filled-in books to look around in, with a big map of The Fellowship of the Ring. They never mix with yours.'),
                Slab(live.hasSamples ? 'Clear them away' : 'Put them on the shelf',
                    onTap: live.hasSamples ? store.removeSamples : store.addSamples),
                head('AI, only if you want it'),
                say('Off unless you turn it on. Finding people, drawing them and connecting them all happen on the phone without it.'),
                say('What it adds is answers to questions, from your own map only. A model that has read the book will happily spoil it, so SYL checks every sentence and throws out anything your map doesn’t back up. It can still get things wrong.'),
                Wrap(spacing: 7, runSpacing: 7, children: [
                  Pick('Off', on: !st.aiEnabled, onTap: () => store.updateSettings((s) => s.aiEnabled = false)),
                  Pick('On', on: st.aiEnabled, onTap: () => store.updateSettings((s) => s.aiEnabled = true)),
                ]),
                if (st.aiEnabled) ...[
                  const SizedBox(height: 16),
                  const Label('Where does it run?'),
                  const SizedBox(height: 6),
                  Wrap(spacing: 7, runSpacing: 7, children: [
                    Pick('On my computer', on: !_online, onTap: () => _runs(false)),
                    Pick('Online', on: _online, onTap: () => _runs(true)),
                  ]),
                  const SizedBox(height: 12),
                  if (!_online) ...[
                    say('Free and private. Install LM Studio on your computer, download any model in it, start its server and let it serve the local network. It shows you an address: type it here.'),
                    Field(controller: _url, label: 'The address it shows', hint: 'http://192.168.1.20:1234', keyboard: TextInputType.url, caps: TextCapitalization.none, onChanged: _saveAi),
                  ] else ...[
                    say('Make an account at openrouter.ai, copy a key from there, and paste it here. Your questions and that book’s map are sent to them, and most models cost a little.'),
                    Field(controller: _key, label: 'Your key', secret: true, caps: TextCapitalization.none, onChanged: _saveAi),
                    const SizedBox(height: 4),
                    say('Stays on this phone. Never in a backup.'),
                    Field(controller: _model, label: 'Which model', hint: 'Copy its name from their site', caps: TextCapitalization.none, onChanged: _saveAi),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    Slab('Try it', onTap: st.aiUrl.isEmpty ? null : _tryIt),
                    const SizedBox(width: 14),
                    if (_test != null) Expanded(child: Label(_test!)),
                  ]),
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerLeft, child: Pick(_all ? 'Fewer settings' : 'Another server', on: false, onTap: () => setState(() => _all = !_all))),
                  if (_all) ...[
                    const SizedBox(height: 12),
                    say('Ollama and anything else that speaks the OpenAI format works too.'),
                    if (_online)
                      Field(controller: _url, label: 'Server address', keyboard: TextInputType.url, caps: TextCapitalization.none, onChanged: _saveAi)
                    else ...[
                      Field(controller: _key, label: 'Key, if it needs one', secret: true, caps: TextCapitalization.none, onChanged: _saveAi),
                      const SizedBox(height: 14),
                      Field(controller: _model, label: 'Model', hint: 'Leave empty for whatever is loaded', caps: TextCapitalization.none, onChanged: _saveAi),
                    ],
                  ],
                ],
                head('How faces are drawn'),
                say('From the words you write about someone. Try some on a face.'),
                Slab('Drawing with words', onTap: () => openPage<void>(context, 5, const FacesPage())),
                head('Looking books up'),
                say('When you type a title, it is sent to Open Library to find the author, the cover and the chapters, and to Wikidata for the series. Nothing about your maps is sent. SYL never fetches a plot or a list of characters, so it can’t spoil anything.'),
                head('Good to know'),
                say('On a big map, move away to see only the groups. Tap one, or come closer, to see everyone in it.'),
                say('Hold a face to drag it somewhere else. It stays where you put it.'),
                say('In another reading app, select a name or a passage, choose Share, and pick SYL 2 to send it here.'),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
