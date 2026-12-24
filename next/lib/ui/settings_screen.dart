import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/ai.dart' show chatUri;
import '../core/model.dart';
import '../core/store.dart';
import 'theme.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Store store;
  late final TextEditingController _url, _key, _model;
  String? testResult;

  @override
  void initState() {
    super.initState();
    store = StoreScope.read(context);
    _url = TextEditingController(text: store.lib.settings.aiUrl);
    _key = TextEditingController(text: store.lib.settings.aiKey);
    _model = TextEditingController(text: store.lib.settings.aiModel);
  }

  @override
  void dispose() {
    _url.dispose();
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  void _saveAi() => store.updateSettings((s) {
        s.aiUrl = _url.text.trim();
        s.aiKey = _key.text.trim();
        s.aiModel = _model.text.trim();
      });

  Future<void> _test() async {
    _saveAi();
    setState(() => testResult = 'Checking…');
    try {
      final chat = chatUri(_url.text);
      final models = chat.replace(path: chat.path.replaceAll('/chat/completions', '/models'));
      final res = await http.get(models, headers: {
        if (_key.text.trim().isNotEmpty) 'Authorization': 'Bearer ${_key.text.trim()}',
      }).timeout(const Duration(seconds: 10));
      setState(() => testResult = res.statusCode == 200
          ? 'Connected. ${_modelCount(res.body)}'
          : 'The server answered ${res.statusCode}.');
    } catch (_) {
      setState(() => testResult = "Couldn't reach it. Is the server running and on this Wi-Fi?");
    }
  }

  String _modelCount(String body) {
    try {
      final n = ((jsonDecode(body) as Map)['data'] as List).length;
      return n == 1 ? '1 model available.' : '$n models available.';
    } catch (_) {
      return '';
    }
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final text = store.exportJson();
    if (kIsWeb) {
      messenger.showSnackBar(const SnackBar(content: Text('Backups work in the phone app.')));
      return;
    }
    final dir = await getTemporaryDirectory();
    final d = DateTime.now();
    final name =
        'syl-backup-${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}.json';
    final f = File('${dir.path}/$name');
    await f.writeAsString(text);
    await SharePlus.instance.share(ShareParams(
      files: [XFile(f.path, mimeType: 'application/json')],
      subject: 'SYL backup',
    ));
  }

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFiles();
    if (picked.isEmpty) return;
    final bytes = await picked.first.readAsBytes();
    try {
      final r = store.importJson(utf8.decode(bytes));
      messenger.showSnackBar(SnackBar(
          content: Text(r.total == 0
              ? 'Nothing new in that backup.'
              : 'Merged: ${r.books} books, ${r.notes} notes, ${r.entries} entries.')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text("That file isn't a SYL backup.")));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Syl.of(context);
    final st = StoreScope.of(context).lib.settings;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: s.bg,
        surfaceTintColor: Colors.transparent,
        title: Text('Settings', style: serif(22, weight: 450, color: s.ink)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          const SectionLabel('Look'),
          SegmentedButton<ThemeChoice>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: ThemeChoice.system, label: Text('Auto')),
              ButtonSegment(value: ThemeChoice.ink, label: Text('Ink')),
              ButtonSegment(value: ThemeChoice.paper, label: Text('Paper')),
            ],
            selected: {st.theme},
            onSelectionChanged: (v) => store.updateSettings((x) => x.theme = v.first),
          ),
          const SizedBox(height: 28),
          const SectionLabel('Your data'),
          Text(
            'Everything lives on this phone, in one file. Back it up to Drive, email or your PC '
            'with Export. Import merges a backup in: the newer edit of anything wins, and nothing is lost.',
            style: sans(14.5, color: s.dim, height: 1.5),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _export,
                icon: const Icon(Icons.ios_share_rounded, size: 20),
                label: const Text('Export'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: s.raised, foregroundColor: s.ink),
                onPressed: _import,
                icon: const Icon(Icons.download_rounded, size: 20),
                label: const Text('Import'),
              ),
            ),
          ]),
          const SizedBox(height: 32),
          const SectionLabel('Sample library'),
          Text(
            store.sampleMode
                ? 'You\'re in the sample library. Going back throws it away and brings yours back exactly as it was.'
                : 'Five books with notes, a Codex and a year of reading, to see SYL full. '
                    'Your own library is set aside while you look, and comes back untouched.',
            style: sans(14.5, color: s.dim, height: 1.5),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: s.raised, foregroundColor: s.ink),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (store.sampleMode) {
                await store.leaveSample();
              } else {
                await store.trySample();
              }
              nav.popUntil((r) => r.isFirst);
            },
            icon: Icon(store.sampleMode ? Icons.undo_rounded : Icons.auto_stories_outlined, size: 20),
            label: Text(store.sampleMode ? 'Back to my library' : 'Look around the sample library'),
          ),
          const SizedBox(height: 32),
          const SectionLabel('AI (optional)'),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
            decoration: BoxDecoration(color: s.surface, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(
                child: Text('Ask your notes', style: sans(16, weight: 600, color: s.ink)),
              ),
              Switch(
                value: st.aiEnabled,
                onChanged: (v) => store.updateSettings((x) => x.aiEnabled = v),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Text(
            'Off by default, and nothing else in SYL needs it. When on, it answers questions '
            'using only the notes you can see. Every sentence has to cite your notes, and '
            'SYL deletes any sentence that names something your notes never mention, '
            'because that came from the model\'s memory of the book.',
            style: sans(14.5, color: s.dim, height: 1.5),
          ),
          if (st.aiEnabled) ...[
            const SizedBox(height: 16),
            TextField(
              controller: _url,
              onChanged: (_) => _saveAi(),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'Server address',
                hintText: 'http://192.168.1.20:1234',
                helperText: 'Any OpenAI-compatible server: LM Studio, Ollama, OpenRouter…',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _key,
              onChanged: (_) => _saveAi(),
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'API key (if it needs one)',
                helperText: 'Kept on this phone only. Never put in a backup.',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              onChanged: (_) => _saveAi(),
              decoration: const InputDecoration(
                labelText: 'Model (optional)',
                helperText: 'Leave empty to use whatever the server has loaded.',
              ),
            ),
            const SizedBox(height: 12),
            Row(children: [
              TextButton.icon(
                onPressed: _test,
                icon: const Icon(Icons.wifi_tethering_rounded, size: 20),
                label: const Text('Test connection'),
              ),
              const SizedBox(width: 8),
              if (testResult != null)
                Expanded(child: Text(testResult!, style: sans(14, color: s.dim))),
            ]),
          ],
          const SizedBox(height: 36),
          Center(
            child: Column(children: [
              const RibbonTail(width: 10, length: 30),
              const SizedBox(height: 10),
              Text('SYL 2', style: serif(18, weight: 500, italic: true, color: s.ink)),
              Text('Rebuilt from a blank page, December 2026.',
                  style: sans(13, color: s.faint)),
            ]),
          ),
        ],
      ),
    );
  }
}
