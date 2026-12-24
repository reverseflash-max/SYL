// Reads one line the way a friend would.
//
// "vin is reen's sister and hates camon" becomes three people and two ties,
// on the phone, with no AI and no special symbols. It isn't a language
// model: it knows names, about eighty relationship words and the shapes of
// sentences people use for them. Whatever it finds is shown before it is
// saved, so a wrong guess costs one tap.

import 'model.dart';
import 'relations.dart';
import 'words.dart';

class Who {
  Who(this.name, {this.id, this.kind = Kind.person});

  /// Set when this is someone already on the map.
  final String? id;
  String name;
  Kind kind;
  String? group;
  bool died = false;
  bool get isNew => id == null;
}

class FoundTie {
  FoundTie(this.a, this.b, this.type, this.label);
  final Who a, b;
  final TieType type;

  /// See TieState.label.
  final String label;
}

class Reading {
  final people = <Who>[];
  final ties = <FoundTie>[];

  /// "Strider is really Aragorn": a new name for someone.
  final aliases = <({Who who, String name})>[];
}

const _verbs = <(String, TieType, String, bool)>[
  // pattern, type, label, flipped (b does it to a)
  ('loves|adores|falls in love with|fell in love with|is in love with|is falling for|has a crush on', TieType.love, 'in love with', false),
  ('marries|married to|married|is married to|weds', TieType.love, 'married to', false),
  ('kisses|kissed', TieType.love, 'kissed', false),
  ('is engaged to|proposes to|proposed to', TieType.love, 'engaged to', false),
  ('hates|despises|loathes|hated|detests|can\'t stand', TieType.enemy, 'hates', false),
  ('distrusts|doesn\'t trust|does not trust|suspects', TieType.enemy, 'distrusts', false),
  ('falls out with|fell out with|argues with|argued with|breaks with|turns against|turned against|turns on|turned on', TieType.enemy, 'fell out with', false),
  ('makes up with|made up with|makes peace with|made peace with|forgives|forgave', TieType.friend, 'friend', false),
  ('lies to|lied to|tricks|tricked|deceives|deceived', TieType.enemy, 'lied to', false),
  ('betrays|betrayed|double-crosses', TieType.enemy, 'betrayed', false),
  ('kills|killed|murders|murdered|executes|executed|stabs|stabbed to death', TieType.enemy, 'killed', false),
  ('(?:was|is|gets|got|being) (?:killed|murdered|executed|stabbed|hanged|poisoned) by|killed by|murdered by', TieType.enemy, 'killed', true),
  ('attacks|attacked|fights|fought|stabbed|duels|threatens|threatened', TieType.enemy, 'fought', false),
  ('kidnaps|kidnapped|captures|captured|imprisons|imprisoned|locks up', TieType.enemy, 'captured', false),
  ('blackmails|cheats|cheated|robs|robbed|steals from|stole from', TieType.enemy, 'stole from', false),
  ('fears|is afraid of|is scared of', TieType.enemy, 'afraid of', false),
  ('is jealous of|envies', TieType.enemy, 'jealous of', false),
  ('works for|worked for|serves|served|obeys|follows|reports to|is loyal to|swears loyalty to|swore loyalty to', TieType.serves, 'works for', false),
  ('spies for|is spying for', TieType.serves, 'spies for', false),
  ('spies on|is spying on', TieType.enemy, 'spies on', false),
  ('guards|protects|protected|looks after|takes care of', TieType.friend, 'protects', false),
  ('leads|commands|hires|hired|employs|recruits|recruited', TieType.serves, 'works for', true),
  ('teaches|taught|trains|trained|mentors|is teaching|is training', TieType.serves, 'taught by', true),
  ('learns from|is trained by|is taught by', TieType.serves, 'taught by', false),
  ('likes|liked|admires|respects', TieType.friend, 'likes', false),
  ('trusts|befriends|befriended|is friends with|is close to|makes friends with|made friends with', TieType.friend, 'trusts', false),
  ('saves|saved|rescues|rescued|helps|helped|heals|healed', TieType.friend, 'helped', false),
  ('joins|joined|teams up with|travels with|goes with|is with|(?:sets off|leaves|escapes|runs away|sets out|goes|travels|walks|rides|sails|sneaks) (?:\\w+ ){0,2}?with', TieType.friend, 'travels with', false),
  ('raises|raised|adopts|adopted', TieType.family, 'raised by', true),
  ('is related to', TieType.family, 'related to', false),
  ('meets|met|knows|talks to|talked to|visits|visited|finds|found|sees|saw|warns|warned|tells|told|asks|asked|writes to|dances with|danced with|introduces|introduced|remembers|recognises|recognizes', TieType.met, 'met', false),
  ('lives in|lives at|lives on|is staying at|stays at', TieType.met, 'lives in', false),
  ('is from|comes from|grew up in|was born in', TieType.met, 'from', false),
  ('rules|runs|is in charge of', TieType.met, 'runs', false),
  ('owns|has|carries|wears|keeps|wields|finds the|steals the|stole the', TieType.met, 'has', false),
];

const _plural = <String, (TieType, String)>{
  'siblings': (TieType.family, 'sibling'), 'brothers': (TieType.family, 'brother'),
  'sisters': (TieType.family, 'sister'), 'twins': (TieType.family, 'twin'),
  'cousins': (TieType.family, 'cousin'), 'family': (TieType.family, 'family'),
  'related': (TieType.family, 'related to'),
  'friends': (TieType.friend, 'friend'), 'best friends': (TieType.friend, 'best friend'),
  'old friends': (TieType.friend, 'old friend'), 'allies': (TieType.friend, 'ally'),
  'partners': (TieType.friend, 'partner'),
  'enemies': (TieType.enemy, 'enemy'), 'rivals': (TieType.enemy, 'rival'),
  'married': (TieType.love, 'married to'), 'engaged': (TieType.love, 'engaged to'),
  'in love': (TieType.love, 'in love with'), 'lovers': (TieType.love, 'lover'),
  'dating': (TieType.love, 'in love with'), 'together': (TieType.love, 'in love with'),
};

const _groupWord =
    'crew|gang|house|clan|army|team|guild|rebellion|court|order|company|band|circle|fellowship|watch|guard|club|cult|family';
const _placeWord =
    'city|town|village|castle|inn|tavern|kingdom|country|island|planet|forest|mountain|river|colony|capital|school|palace|fortress|place|prison|mansion';
const _thingWord = 'sword|ring|book|weapon|map|stone|metal|potion|knife|amulet|currency|drug|ship|key';

final _nouns = () {
  final l = relationNouns.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  return l.join('|');
}();
const _adj =
    '(?:best|old|older|elder|younger|little|big|dead|late|adopted|adoptive|foster|half|twin|close|good|new|only|first|second|loyal|sworn|worst|long-lost|former|childhood|trusted|oldest|eldest|youngest|own|secret|estranged|step|dear|true)[ -]';
const _keepAdj = {'best', 'old', 'half', 'sworn', 'adopted', 'foster', 'former', 'childhood', 'secret'};
const _filler = '(?:actually |secretly |really |now |also |still |just |then |apparently |probably |only |once )';

/// A name that isn't on the map yet: a run of capitalised words.
final _newName = RegExp(
    r"(?:(?:Mr|Mrs|Ms|Dr|St)\. ?)?\p{Lu}[\p{L}\p{N}\-]*(?:['’]\p{Lu}[\p{L}\p{N}]+)?"
    r"(?:(?: (?:of|the|de|du|la|van|von|al|bin|of the))? \p{Lu}[\p{L}\p{N}\-]*(?:['’]\p{Lu}[\p{L}\p{N}]+)?)*",
    unicode: true);

String tidyName(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  s = s.replaceAll(RegExp(r'^[@#"“”‘\[\(]+|[\]\)"“”.,;:!?]+$'), '').trim();
  if (s.isEmpty) return s;
  // Typed in a hurry: "vin" is Vin, "elend venture" is Elend Venture.
  if (s == s.toLowerCase()) {
    const small = {'of', 'the', 'de', 'von', 'van', 'la', 'and'};
    final w = s.split(' ');
    s = [
      for (var i = 0; i < w.length; i++)
        (i > 0 && small.contains(w[i])) || w[i].isEmpty
            ? w[i]
            : w[i][0].toUpperCase() + w[i].substring(1)
    ].join(' ');
  }
  return s;
}

/// Reads [text]. With [subject], the text is about that person, so "Reen's
/// sister, hates Camon" is understood as being about them.
Reading understand(String text, Iterable<Person> known, {String? subject, String? subjectId}) {
  final out = Reading();
  final who = <Who>[];

  int indexOf(String name, {String? id, Kind? kind}) {
    final l = name.toLowerCase();
    for (var i = 0; i < who.length; i++) {
      if (id != null && who[i].id == id) return i;
      if (id == null && who[i].name.toLowerCase() == l) return i;
      // "Reen" and "Reen's" and "Mr. Bennet" stay themselves; "Elend" after
      // "Elend Venture" is the same person.
      if (id == null && who[i].isNew && who[i].name.toLowerCase().startsWith('$l ')) return i;
    }
    who.add(Who(name, id: id, kind: kind ?? Kind.person));
    return who.length - 1;
  }

  if (subject != null) indexOf(subject, id: subjectId);

  final byName = <String, Person>{};
  for (final p in known) {
    for (final n in p.allNames) {
      if (n.trim().length > 1) byName.putIfAbsent(n.trim().toLowerCase(), () => p);
    }
    final short = shortName(p.name).toLowerCase();
    if (short.length > 2) byName.putIfAbsent(short, () => p);
  }
  final knownRe = byName.isEmpty
      ? null
      : RegExp(
          '(?<![\\p{L}\\p{N}⟦])(${(byName.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).map(RegExp.escape).join('|')})(?![\\p{L}\\p{N}⟧])',
          unicode: true,
          caseSensitive: false);

  var s = ' ${text.replaceAll('’', "'").replaceAll(RegExp(r'@\[?'), '').replaceAll(']', '')} ';

  // Names already on the map, in any case.
  if (knownRe != null) {
    s = s.replaceAllMapped(knownRe, (m) {
      final raw = m.group(1)!;
      final p = byName[raw.toLowerCase()]!;
      // A lower-case everyday word ("will", "rose") is just the word.
      if (raw == raw.toLowerCase() && commonWords.contains(raw)) return raw;
      return '⟦${indexOf(p.name, id: p.id, kind: p.kind)}⟧';
    });
  }
  if (subject != null) {
    s = s.replaceAll(
        RegExp('(?<![\\p{L}\\p{N}⟦])${RegExp.escape(subject)}(?![\\p{L}\\p{N}⟧])',
            unicode: true, caseSensitive: false),
        '⟦0⟧');
  }

  // New names, by their capitals.
  s = s.replaceAllMapped(_newName, (m) {
    var raw = m.group(0)!;
    var lead = '';
    while (true) {
      final cut = raw.indexOf(' ');
      final first = cut < 0 ? raw : raw.substring(0, cut);
      final low = first.toLowerCase().replaceAll('.', '');
      const honor = {
        'mr', 'mrs', 'ms', 'miss', 'dr', 'st', 'lord', 'lady', 'sir', 'king', 'queen',
        'captain', 'prince', 'princess', 'uncle', 'aunt', 'professor', 'old', 'colonel',
        'master', 'father', 'mother', 'sister', 'brother', 'house',
      };
      if (cut >= 0 && honor.contains(low)) break;
      if (!commonWords.contains(low) && low != 'i') break;
      final start = m.start + lead.length;
      final before = s.substring(0, start).trimRight();
      final sentenceStart = before.isEmpty || '.!?;:"\n'.contains(before[before.length - 1]);
      // "Will hates Rose": mid-sentence capitals are names even when the
      // word is ordinary. At the start of a sentence they usually aren't.
      if (!sentenceStart && first != 'I' && first.length > 2) break;
      if (cut < 0) {
        final after = s.substring(m.end);
        if (sentenceStart && RegExp('^(?: $_filler*(?:$_strongVerb)\\b|\'s )').hasMatch(after) &&
            !_pronoun.contains(low)) {
          break;
        }
        return lead + raw;
      }
      lead += '$first ';
      raw = raw.substring(cut + 1);
    }
    final before = (s.substring(0, m.start) + lead).toLowerCase();
    var kind = Kind.person;
    if (RegExp(r'\b(?:in|at|into|inside|near|towards|reach|reaches|city of|town of|called the) (?:the )?$')
            .hasMatch(before) &&
        !RegExp(r'\b(?:interested|believes) in $').hasMatch(before)) {
      kind = Kind.place;
    }
    if (RegExp('^,? (?:is|was|,) ?(?:a|an|the|this|some) (?:\\w+ ){0,2}(?:$_placeWord)\\b')
        .hasMatch(s.substring(m.end))) {
      kind = Kind.place;
    }
    if (RegExp('^,? (?:is|was|,) ?(?:a|an|the|this|some) (?:\\w+ ){0,2}(?:$_thingWord)\\b')
        .hasMatch(s.substring(m.end))) {
      kind = Kind.thing;
    }
    return '$lead⟦${indexOf(raw.replaceAll(RegExp(r"'s$"), ''), kind: kind)}⟧';
  });

  // One clause at a time, carrying the subject along: "Vin is Reen's sister
  // and hates Camon" is two clauses about Vin.
  final clauses = <String>[];
  for (final sentence in s.split(RegExp(r'[.;!?\n]+(?=\s|$)'))) {
    final parts = sentence.split(RegExp(
        ',? (?:and|but|then|who|while|because|so) (?=$_filler*(?:he |she |they |(?:$_startVerb)\\b))|, (?=(?!⟦))|,(?= ⟦\\d+⟧(?:\'s)? $_filler*(?:$_startVerb|(?:$_adj)?(?:$_nouns))\\b)'));
    clauses.addAll(parts);
  }

  String? last = subject != null ? '⟦0⟧' : null;
  var firstClause = true;
  for (var c in clauses) {
    c = c.trim();
    if (c.isEmpty) continue;
    if (last != null) {
      c = c
          .replaceFirst(RegExp(r'^(?:and |but |then )?(?:he|she|they|it)\b', caseSensitive: false), last)
          .replaceAll(RegExp(r'\b(?:his|her|their)(?= (?:\w+[ -]){0,2}(?:' '$_nouns)\\b)', caseSensitive: false), "$last's");
      // "Aragorn is in love with her": her is whoever we were on about.
      if (c.startsWith('⟦') && !c.startsWith(last)) {
        c = c.replaceFirst(RegExp(r'\b(?:her|him|them)$'), last);
      }
      if (RegExp('^(?:and |but )?$_filler*(?:$_startVerb)\\b', caseSensitive: false).hasMatch(c)) {
        c = '$last ${c.replaceFirst(RegExp(r'^(?:and|but) '), '')}';
      } else if ((subject != null || !firstClause) && !c.startsWith('⟦') ||
          subject != null && RegExp("^⟦\\d+⟧'s? ").hasMatch(c)) {
        // "Reen's sister", "sister of Reen", "a thief in Camon's crew".
        if (!c.startsWith(last) ) c = '$last is $c';
      }
    }
    firstClause = false;
    _clause(c, who, indexOf, out);
    final m = RegExp(r'⟦(\d+)⟧').firstMatch(c);
    if (m != null && subject == null) last = m.group(0);
  }

  out.people.addAll(who);
  return out;
}

const _pronoun = {'he', 'she', 'they', 'it', 'we', 'you', 'who', 'that', 'this', 'everyone', 'nobody', 'someone', 'one', 'what', 'there', 'i'};
final _strongVerb = '${_verbs.map((v) => v.$1).join('|')}|is|was|dies|died';
final _startVerb = '$_strongVerb|has|are|were|joins|becomes|became|turns out';

typedef _Index = int Function(String name, {String? id, Kind? kind});

void _clause(String c, List<Who> who, _Index indexOf, Reading out) {
  // A slot is a name we've marked, or a lower-case word where only a name
  // can go.
  const slot = r"(?:⟦(\d+)⟧|(?<![a-z\-])([a-z][a-z\-]{2,})(?![a-z\-]))";
  Who? take(String? idx, String? word) {
    if (idx != null) return who[int.parse(idx)];
    if (word == null || commonWords.contains(word) || relationNouns.containsKey(word)) return null;
    if (word.endsWith('ly') || word.endsWith('ing')) return null;
    return who[indexOf(tidyName(word))];
  }

  void tie(Who? a, Who? b, TieType type, String label) {
    if (a == null || b == null || identical(a, b)) return;
    if (out.ties.any((t) => identical(t.a, a) && identical(t.b, b) && t.label == label)) return;
    // A real relationship beats "met", for the same pair in the same line.
    final i = out.ties.indexWhere(
        (t) => (identical(t.a, a) && identical(t.b, b)) || (identical(t.a, b) && identical(t.b, a)));
    if (i >= 0) {
      if (type == TieType.met) return;
      if (out.ties[i].type == TieType.met) out.ties.removeAt(i);
    }
    out.ties.add(FoundTie(a, b, type, label));
  }

  (TieType, String) noun(String adj, String n) {
    n = n.toLowerCase();
    if (n == 'mom' || n == 'mum') n = 'mother';
    if (n == 'dad') n = 'father';
    final keep = [
      for (final w in adj.toLowerCase().split(RegExp(r'[ -]'))) if (_keepAdj.contains(w)) w
    ].join(' ');
    return (relationNouns[n]!, keep.isEmpty ? n : '$keep $n');
  }

  const be =
      "(?:is|was|are|'s|becomes|became|turns out to be|turned out to be|must be|might be|as)";

  // Vin is Reen's little sister.
  for (final m in RegExp(
          "$slot,? $be? ?$_filler*(?:the |a |an )?$slot's? ((?:$_adj){0,2})($_nouns)\\b(?! (?:is|was|named|called)\\b)",
          caseSensitive: false)
      .allMatches(c)) {
    if (!m.group(0)!.contains("'")) continue;
    final a = take(m.group(1), m.group(2)), b = take(m.group(3), m.group(4));
    final (t, l) = noun(m.group(5)!, m.group(6)!);
    // "Reen's sister Vin": the name after the noun is who it's about.
    final after = RegExp("^,? $slot").firstMatch(c.substring(m.end));
    final who2 = after == null ? null : take(after.group(1), after.group(2));
    if (who2 != null && !RegExp(' $be ').hasMatch(m.group(0)!)) {
      tie(who2, b, t, l);
    } else {
      tie(a, b, t, l);
    }
  }
  // Reen's sister (is) Vin.
  for (final m in RegExp(
          "$slot's ((?:$_adj){0,2})($_nouns),? ?(?:$be |named |called )?$slot", caseSensitive: false)
      .allMatches(c)) {
    final b = take(m.group(1), m.group(2)), a = take(m.group(5), m.group(6));
    final (t, l) = noun(m.group(3)!, m.group(4)!);
    final before = c.substring(0, m.start).trimRight();
    if (before.endsWith('is') || before.endsWith('was')) continue;
    tie(a, b, t, l);
  }
  // Vin is the sister of Reen / heir to the throne of Gondor.
  for (final m in RegExp(
          "$slot,? $be? ?$_filler*(?:the |a |an )?((?:$_adj){0,2})($_nouns) (?:of|to|for|with) (?:the )?$slot",
          caseSensitive: false)
      .allMatches(c)) {
    final a = take(m.group(1), m.group(2)), b = take(m.group(5), m.group(6));
    final (t, l) = noun(m.group(3)!, m.group(4)!);
    tie(a, b, t, l);
  }
  // Vin and Kelsier are friends.
  final pl = (_plural.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|');
  for (final m in RegExp(
          "$slot (?:and|&) $slot (?:are|were|become|became|get|got|used to be) $_filler*(?:\\w+ ){0,2}?($pl)\\b",
          caseSensitive: false)
      .allMatches(c)) {
    final (t, l) = _plural[m.group(5)!.toLowerCase()]!;
    tie(take(m.group(1), m.group(2)), take(m.group(3), m.group(4)), t, l);
  }

  // Strider is really Aragorn.
  final alias = RegExp(
          "⟦(\\d+)⟧,? (?:is really|is actually|is secretly|was really|was actually|turns out to be|turned out to be|aka|a\\.k\\.a\\.|(?:is |was )?also (?:known as|called)|(?:is |was )?called|(?:'s|whose) real name is|is|=) (?:really |actually |secretly )?⟦(\\d+)⟧(?!')\\s*\$",
          caseSensitive: false)
      .firstMatch(c.trim());
  if (alias != null) {
    final a = who[int.parse(alias.group(1)!)], b = who[int.parse(alias.group(2)!)];
    if (!identical(a, b)) {
      if (b.isNew) {
        out.aliases.add((who: a, name: b.name));
      } else if (a.isNew) {
        out.aliases.add((who: b, name: a.name));
      } else {
        tie(a, b, TieType.met, 'is really');
      }
    }
  }

  // In Kelsier's crew / of House Venture.
  for (final m in RegExp(
          "$slot,? (?:$be |joins |joined |leads |runs |belongs to )?$_filler*(?:\\w+ ){0,3}?(?:in|of|to|from|joins|joined|leads|runs|with|member of|belongs to)? ?(?:the )?$slot's ((?:\\w+ )?(?:$_groupWord))\\b(?!')",
          caseSensitive: false)
      .allMatches(c)) {
    final a = take(m.group(1), m.group(2)), b = take(m.group(3), m.group(4));
    if (a == null || b == null || identical(a, b)) continue;
    if (m.group(5)!.toLowerCase() == 'family') continue;
    final g = "${shortName(b.name)}'s ${m.group(5)!.toLowerCase()}";
    a.group ??= g;
    b.group ??= g;
    if (!RegExp('leads|runs', caseSensitive: false).hasMatch(m.group(0)!)) {
      tie(a, b, TieType.serves, 'works for');
    }
  }
  for (final m in RegExp(r"⟦(\d+)⟧.*?\b(?:of|from|joins|joined|in) ⟦(\d+)⟧").allMatches(c)) {
    final b = who[int.parse(m.group(2)!)];
    if (RegExp('^(?:House|Clan|Order|Company|Team) ').hasMatch(b.name)) {
      who[int.parse(m.group(1)!)].group ??= b.name;
      b.kind = Kind.thing;
    }
  }

  // Vin hates Camon.
  for (final v in _verbs) {
    for (final m in RegExp("$slot $_filler*(?:has |had |have )?$_filler*(?:${v.$1})(?: the)? $slot(?!'s (?:\\w+ ){0,1}(?:$_nouns|$_groupWord)\\b)",
            caseSensitive: false)
        .allMatches(c)) {
      final a = take(m.group(1), m.group(2)), b = take(m.group(3), m.group(4));
      if (a == null || b == null) continue;
      if (v.$3 == 'lives in' || v.$3 == 'from') b.kind = b.isNew ? Kind.place : b.kind;
      // "has red" is not a tie; "has the Ring" is.
      v.$4 ? tie(b, a, v.$2, v.$3) : tie(a, b, v.$2, v.$3);
      if (v.$3 == 'killed') (v.$4 ? a : b).died = true;
    }
  }
  // "Darcy insults Elizabeth": any other verb is worth a line too, in the
  // reader's own word.
  for (final m in RegExp(r"⟦(\d+)⟧ ([a-z]+(?:s|ed)) (?:the )?⟦(\d+)⟧(?!')").allMatches(c)) {
    if (const {'is', 'was', 'has', 'as'}.contains(m.group(2))) continue;
    final a = who[int.parse(m.group(1)!)], b = who[int.parse(m.group(3)!)];
    if (!out.ties.any((t) => identical(t.a, a) && identical(t.b, b))) tie(a, b, TieType.met, m.group(2)!);
  }
  // "sets off with Sam and Pippin": Pippin is along too.
  final also = RegExp(r'⟦(\d+)⟧(?:,? (?:and|&) |, )⟦(\d+)⟧\s*$').firstMatch(c);
  if (also != null) {
    final x = who[int.parse(also.group(1)!)], y = who[int.parse(also.group(2)!)];
    for (final t in [...out.ties]) {
      if (identical(t.b, x) && !identical(t.a, y)) tie(t.a, y, t.type, t.label);
    }
  }
  // Someone died.
  for (final m in RegExp(
          "⟦(\\d+)⟧ $_filler*(?:dies|died|is dead|was dead|is killed|was killed|gets killed|got killed|is murdered|was murdered|sacrifices (?:him|her|them)sel)",
          caseSensitive: false)
      .allMatches(c)) {
    who[int.parse(m.group(1)!)].died = true;
  }
}
