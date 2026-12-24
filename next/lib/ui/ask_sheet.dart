import 'package:material_ui/material_ui.dart';

import '../core/ai.dart';
import '../core/relations.dart';
import 'theme.dart';
import 'widgets.dart';

/// Optional AI. Answers from your own map, or says it can't.
class AskSheet extends StatefulWidget {
  const AskSheet({super.key, required this.bookId, this.personId});
  final String bookId;
  final String? personId;
  @override
  State<AskSheet> createState() => _AskSheetState();
}

class _AskSheetState extends State<AskSheet> {
  final _q = TextEditingController();
  GroundedAnswer? _answer;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _go(String q) async {
    if (q.trim().isEmpty || _busy) return;
    _q.text = q;
    final store = StoreScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
      _answer = null;
    });
    try {
      final a = await ask(store.lib.settings, store.cast(store.lib.book(widget.bookId)!), q, personId: widget.personId);
      if (mounted) setState(() => _answer = a);
    } on AiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Paper.of(context);
    final who = StoreScope.of(context).lib.person(widget.personId);
    final a = _answer;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(who == null ? 'Ask about the story' : 'Ask about ${shortName(who.name)}', style: sign(28, color: p.ink)),
          const SizedBox(height: 12),
          Field(controller: _q, hint: 'Why does nobody trust them?', action: TextInputAction.send, onSubmit: _go),
          const SizedBox(height: 8),
          Wrap(spacing: 7, runSpacing: 7, children: [
            for (final q in [if (who != null) 'Who is ${shortName(who.name)}?', 'What happened last?', 'Who is on whose side?'])
              Pick(q, on: false, onTap: () => _go(q)),
          ]),
          const SizedBox(height: 14),
          if (_busy) LinearProgressIndicator(color: p.ink, backgroundColor: p.field, minHeight: 5),
          if (_error != null) Text(_error!, style: text(18, color: p.enemy)),
          if (a != null) ...[
            for (final s in a.sentences)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text.rich(TextSpan(style: text(20, color: p.ink), children: [
                  TextSpan(text: s.text),
                  if (s.noteIds.isNotEmpty)
                    TextSpan(
                        text: '  ch. ${({for (final r in s.noteIds) a.refs[r]!.chapter}.toList()..sort()).join(', ')}',
                        style: text(16, weight: FontWeight.w700, color: p.soft)),
                ])),
              ),
            if (a.sentences.isEmpty) Text("Your map doesn't say.", style: text(20, color: p.ink)),
            if (a.dropped > 0)
              Text('${plural(a.dropped, 'sentence')} left out, because nothing on your map backs ${a.dropped == 1 ? 'it' : 'them'} up.',
                  style: text(16.5, color: p.soft)),
          ],
          const SizedBox(height: 10),
          Text('This is AI, answering only from what is on your map. It can still get things wrong.', style: text(16.5, color: p.soft)),
        ]),
      ),
    );
  }
}
