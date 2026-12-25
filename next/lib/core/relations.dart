// The words for how people are connected, and how to say them from either
// side: if Vin is Reen's sister, Reen's page says "Vin is their sister" and
// Vin's page says "sister of Reen".

import 'model.dart';
import 'words.dart';

/// Relation nouns, "a is b's ___".
const relationNouns = <String, TieType>{
  // family
  'brother': TieType.family, 'sister': TieType.family, 'sibling': TieType.family,
  'twin': TieType.family, 'mother': TieType.family, 'father': TieType.family,
  'mom': TieType.family, 'mum': TieType.family, 'dad': TieType.family,
  'parent': TieType.family, 'son': TieType.family, 'daughter': TieType.family,
  'child': TieType.family, 'cousin': TieType.family, 'uncle': TieType.family,
  'aunt': TieType.family, 'nephew': TieType.family, 'niece': TieType.family,
  'grandfather': TieType.family, 'grandmother': TieType.family,
  'grandson': TieType.family, 'granddaughter': TieType.family,
  'stepbrother': TieType.family, 'stepsister': TieType.family,
  'stepmother': TieType.family, 'stepfather': TieType.family,
  'heir': TieType.family, 'ancestor': TieType.family, 'descendant': TieType.family,
  'guardian': TieType.family, 'ward': TieType.family, 'relative': TieType.family, 'family': TieType.family,
  // love
  'wife': TieType.love, 'husband': TieType.love, 'spouse': TieType.love,
  'lover': TieType.love, 'girlfriend': TieType.love, 'boyfriend': TieType.love,
  'fiance': TieType.love, 'fiancee': TieType.love, 'fiancé': TieType.love,
  'fiancée': TieType.love, 'betrothed': TieType.love, 'ex': TieType.love,
  'crush': TieType.love, 'widow': TieType.love,
  // friends
  'friend': TieType.friend, 'ally': TieType.friend, 'companion': TieType.friend,
  'crewmate': TieType.friend, 'classmate': TieType.friend, 'roommate': TieType.friend,
  'colleague': TieType.friend, 'neighbour': TieType.friend, 'neighbor': TieType.friend,
  'partner': TieType.friend, 'confidant': TieType.friend, 'sidekick': TieType.friend,
  // enemies
  'enemy': TieType.enemy, 'rival': TieType.enemy, 'nemesis': TieType.enemy,
  'killer': TieType.enemy, 'murderer': TieType.enemy, 'captor': TieType.enemy,
  'prisoner': TieType.enemy,
  // serving (a serves b)
  'servant': TieType.serves, 'apprentice': TieType.serves, 'student': TieType.serves,
  'pupil': TieType.serves, 'squire': TieType.serves, 'maid': TieType.serves,
  'butler': TieType.serves, 'gardener': TieType.serves, 'steward': TieType.serves,
  'lieutenant': TieType.serves, 'guard': TieType.serves, 'bodyguard': TieType.serves,
  'employee': TieType.serves, 'assistant': TieType.serves, 'follower': TieType.serves,
  'slave': TieType.serves, 'agent': TieType.serves, 'spy': TieType.serves,
  'soldier': TieType.serves, 'advisor': TieType.serves, 'adviser': TieType.serves,
  'messenger': TieType.serves, 'henchman': TieType.serves, 'minion': TieType.serves,
  // being served (a is b's boss)
  'master': TieType.serves, 'mistress': TieType.serves, 'mentor': TieType.serves,
  'teacher': TieType.serves, 'boss': TieType.serves, 'leader': TieType.serves,
  'captain': TieType.serves, 'king': TieType.serves, 'queen': TieType.serves,
  'lord': TieType.serves, 'commander': TieType.serves, 'employer': TieType.serves,
  'owner': TieType.serves, 'trainer': TieType.serves, 'guide': TieType.serves,
};

/// In these, the person named is the one being served.
const bossNouns = {
  'master', 'mistress', 'mentor', 'teacher', 'boss', 'leader', 'captain', 'king',
  'queen', 'lord', 'commander', 'employer', 'owner', 'trainer', 'guide',
};

const _inverse = <String, String>{
  'brother': 'sibling', 'sister': 'sibling', 'sibling': 'sibling', 'twin': 'twin',
  'mother': 'child', 'father': 'child', 'mom': 'child', 'mum': 'child', 'dad': 'child',
  'parent': 'child', 'son': 'parent', 'daughter': 'parent', 'child': 'parent',
  'cousin': 'cousin', 'uncle': 'nibling', 'aunt': 'nibling',
  'wife': 'spouse', 'husband': 'spouse', 'spouse': 'spouse', 'lover': 'lover',
  'girlfriend': 'partner', 'boyfriend': 'partner', 'betrothed': 'betrothed',
  'friend': 'friend', 'best friend': 'best friend', 'old friend': 'old friend',
  'ally': 'ally', 'companion': 'companion', 'crewmate': 'crewmate',
  'classmate': 'classmate', 'roommate': 'roommate', 'colleague': 'colleague',
  'neighbour': 'neighbour', 'neighbor': 'neighbor', 'partner': 'partner',
  'enemy': 'enemy', 'rival': 'rival', 'nemesis': 'nemesis', 'relative': 'relative', 'family': 'family',
};

String _single(String w) {
  if (relationNouns.containsKey(w)) return w;
  if (w.endsWith('ies')) return '${w.substring(0, w.length - 3)}y';
  if (w == 'wives') return 'wife';
  return w.endsWith('s') ? w.substring(0, w.length - 1) : w;
}

bool _noun(String w) => relationNouns.containsKey(w) || w == 'nibling';
bool _nouns(String w) => !_noun(w) && !_doings.contains(w) && relationNouns.containsKey(_single(w));

/// "Sef mentors Joss" is something Sef does, not two mentors.
const _doings = {'mentors', 'guides', 'guards', 'masters', 'captains', 'spies', 'fathers', 'mothers'};
String _lastWord(String s) => s.trim().split(RegExp(r'\s+')).last.toLowerCase();
bool _kin(String w) => const {TieType.family, TieType.love}.contains(relationNouns[w]);

const _prepositions = {
  'to', 'by', 'with', 'for', 'on', 'in', 'into', 'from', 'of', 'at', 'after', 'through', 'over', 'against', 'about', 'behind', 'under', 'without', //
};

/// Whether the first of the two is the one in charge, so the line's arrow
/// points at them.
bool firstLeads(String label) {
  final l = label.trim().toLowerCase();
  if (pairRoles(l) case final r?) return bossNouns.contains(_lastWord(r.$1));
  if (bossNouns.contains(_lastWord(l))) return true;
  return !RegExp(r'\bby\b').hasMatch(l) &&
      RegExp(r'^(?:\w+ly )?(?:commands?|leads?|led|rules|employs?|employed|hires?|hired|trains?|trained|teaches|taught|mentors|mentored|guides|raised|owns|pays|boss of)\b').hasMatch(l);
}

/// "Mother and son": what each of the two is to the other, in order.
(String, String)? pairRoles(String label) {
  final halves = label.trim().split(RegExp(r'\s+and\s+', caseSensitive: false));
  if (halves.length != 2 || halves.any((h) => h.isEmpty)) return null;
  final x = _lastWord(halves[0]), y = _lastWord(halves[1]);
  if (_prepositions.contains(y) || y.endsWith('s') && !_noun(y) || _phraseStart(halves[0].toLowerCase())) return null;
  if (_noun(x) && _noun(y)) {
    // "Friend and mentor" says two things about one person.
    final served = relationNouns[x] == TieType.serves && relationNouns[y] == TieType.serves && bossNouns.contains(x) != bossNouns.contains(y);
    return _kin(x) && _kin(y) || served ? (halves[0], halves[1]) : null;
  }
  return _noun(x) || _noun(y) ? null : (halves[0], halves[1]);
}

/// Said of both at once: "rivals", "married", "childhood friends".
bool isMutual(String label) {
  final l = label.trim().toLowerCase();
  if (const {'married', 'engaged', 'related', 'in love', 'dating', 'divorced', 'separated', 'estranged', 'family'}.contains(l)) return true;
  if (pairRoles(l) != null) return true;
  final words = l.split(RegExp(r'[\s,;]+'));
  if (_prepositions.contains(words.last) || _phraseStart(l) && !_nouns(words.first)) return false;
  return words.any(_nouns);
}

/// True for "hates", "works for", "in love with": said as "a [label] b".
bool isPhrase(String label) {
  final l = label.trim().toLowerCase();
  if (l.isEmpty || isMutual(l)) return false;
  final said = _said(l);
  final last = _lastWord(said);
  if (last != l && _prepositions.contains(last)) return true;
  return _phraseStart(l);
}

/// "Shares records with, unaware": the part before the comma takes the name.
String _said(String l) => l.split(RegExp(r'\s*[,;(]')).first;

bool _phraseStart(String l) {
  final last = l.split(' ').last;
  if (relationNouns.containsKey(last) || last == 'nibling') return false;
  final words = l.split(' ');
  final first = words.length > 2 && words.first.endsWith('ly') && words.first != 'family' ? words[1] : words.first;
  if (words.length > 1 && _nouns(first)) return false;
  const starts = {
    'in', 'from', 'loyal', 'friends', 'married', 'engaged', 'afraid', 'jealous',
    'related', 'at', 'born', 'is', 'was', 'has', 'met', 'knows', 'close', 'kept',
    'left', 'lost', 'stole', 'took', 'gave', 'sent', 'found', 'fought', 'taught',
    'on', 'same', 'part', 'leads', 'seen', 'bore', 'made', 'forged',
  };
  if (starts.contains(first)) return true;
  if (first.endsWith('ss')) return false;
  return first.endsWith('s') || first.endsWith('ed');
}

String defaultLabel(TieType t) => switch (t) {
      TieType.family => 'family',
      TieType.love => 'in love with',
      TieType.friend => 'friend',
      TieType.serves => 'works for',
      TieType.enemy => 'enemy',
      TieType.met => 'knows',
    };

String typeName(TieType t) => switch (t) {
      TieType.family => 'Family',
      TieType.love => 'Love',
      TieType.friend => 'Friends',
      TieType.serves => 'Works for',
      TieType.enemy => 'Enemies',
      TieType.met => 'Know each other',
    };

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String shortName(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  const titles = {
    'mr', 'mrs', 'miss', 'ms', 'dr', 'sir', 'lady', 'lord', 'captain', 'colonel',
    'king', 'queen', 'prince', 'princess', 'professor', 'the', 'old', 'uncle', 'aunt',
    'farmer', 'father', 'mother', 'brother', 'sister', 'master', 'mistress', 'count', 'countess', 'madame',
    'sergeant', 'general', 'major', 'inspector', 'judge', 'black', 'white', 'red', 'green', 'blue', 'grey', 'big', 'little',
  };
  if (parts.length < 2) return name;
  if (titles.contains(parts.first.toLowerCase().replaceAll('.', ''))) {
    // "Captain Ilya Sorin" is Captain Ilya, but "Mr. Charles Bingley" isn't
    // Mr. Charles.
    const withFirst = {
      'lady', 'lord', 'sir', 'captain', 'king', 'queen', 'prince', 'princess', 'uncle', 'aunt', 'father', 'mother', 'brother', 'sister', 'master', 'mistress', 'count', 'countess', //
    };
    final given = parts.length == 3 && withFirst.contains(parts.first.toLowerCase()) && RegExp(r'^\p{Lu}[\p{L}-]{2,}$', unicode: true).hasMatch(parts[1]);
    return given && !commonWords.contains(parts[1].toLowerCase()) ? '${parts[0]} ${parts[1]}' : name;
  }
  // "Black Riders" is one name, not a rider called Black.
  if (parts.every((w) => commonWords.contains(w.toLowerCase().replaceFirst(RegExp(r's$'), '')))) return name;
  if (RegExp(r'^(of|the)$').hasMatch(parts[1])) return parts.first;
  if (parts.first.length < 3 || parts.first[0] == parts.first[0].toLowerCase()) return name;
  return parts.first;
}

/// What to write next to [other]'s name on [me]'s page.
String tieLine(String label, {required bool meIsA, required String me, required String other}) {
  final l = label.trim();
  if (l.isEmpty) return 'Connected';
  if (pairRoles(l) case final r?) return _cap(meIsA ? r.$2 : r.$1);
  if (isMutual(l)) return _cap(l);
  if (isPhrase(l)) {
    if (!meIsA) return tieSentence(l, other, me);
    return _theirs(l) ? _cap(l) : _cap(_with(l, other));
  }
  // A noun: a is b's label.
  if (!meIsA) return _cap(l);
  final inv = _inverse[l.toLowerCase()];
  if (inv != null) {
    return _cap(inv == 'nibling' ? 'niece or nephew' : inv);
  }
  return '$me is their $l';
}

const _being = {
  'in', 'loyal', 'friends', 'married', 'engaged', 'afraid', 'jealous', 'related', 'at', 'from', 'born', 'close', 'part', //
  'on', 'betrothed', 'devoted', 'indebted', 'sworn', 'promised', 'allied', 'bound', 'opposed', 'paid', 'owed', 'same', 'kept',
  'raised', 'taught', 'trained', 'forged', 'hired', 'employed', 'adopted', 'hunted', 'haunted', 'obsessed',
};

String _low(String l) {
  final words = l.toLowerCase().split(' ');
  final w = words.length > 1 && words.first.endsWith('ly') ? words[1] : words.first;
  if (words.length > 1 && w == 'kept' && !words.contains('by')) return l;
  final by = _lastWord(_said(l)) == 'by';
  const doing = {'raised', 'taught', 'trained', 'forged', 'hired', 'employed', 'adopted', 'hunted', 'haunted', 'paid', 'kept'};
  if (_being.contains(w) && (by || !doing.contains(w)) || by && w.endsWith('ed') || _noun(w)) return 'is $l';
  return l;
}

/// "Makes bottles for her paints" is a whole sentence already, and nobody
/// can tell whose paints.
bool _theirs(String l) => RegExp(r'\b(his|her|their)\s+\w', caseSensitive: false).hasMatch(l);

/// The phrase with the name where it belongs.
String _with(String l, String b) {
  final m = RegExp(r'^(.+?)(\s*[,;(].*)?$').firstMatch(l)!;
  final head = m[1]!, tail = m[2] ?? '';
  final end = RegExp(r'\b(him|her|them)$', caseSensitive: false);
  return end.hasMatch(head) ? '${head.replaceFirst(end, b)}$tail' : '$head $b$tail';
}

/// The whole tie as a sentence: "Vin is Reen's sister", "Vin hates Camon".
String tieSentence(String label, String a, String b) {
  final l = label.trim();
  if (l.isEmpty) return '$a and $b know each other';
  if (isMutual(l)) return '$a and $b are ${_noun(l.toLowerCase()) && l != 'family' ? '${l}s' : l}';
  if (isPhrase(l)) return _theirs(l) ? '$a and $b: $l' : '$a ${_with(_low(l), b)}';
  return "$a is $b's $l";
}

/// The kind of line for words SYL was given, such as "uncle and nephew",
/// "is owed money by" or "duelling rivals".
TieType tieTypeFor(String label) {
  final l = label.toLowerCase();
  bool has(String p) => RegExp('\\b(?:$p)\\b').hasMatch(l);
  if (has(r"hat(?:es|ed)|despises?|distrusts?|betray(?:s|ed)|kill(?:s|ed)|murder(?:s|ed)|fears?|afraid|blackmails?|spies on|spying on|hunts?|threatens?|fights?|fought|enem(?:y|ies)|rivals?|nemesis|against|jealous|captured|feud|suspects?")) {
    return TieType.enemy;
  }
  if (has(r'married|marries|betrothed|engaged|loves?|loved|in love|crush|dating|affair|courting|divorced')) return TieType.love;
  for (final w in l.split(RegExp(r"[^\p{L}']+", unicode: true))) {
    final t = relationNouns[_single(w)];
    if (t != null) return t;
  }
  if (has(r'(?:grand|great|step|half|foster)[- ]?\w+|related|kin|raised|adopted|born')) return TieType.family;
  if (has(r'commands?|leads?|rules|employs?|hires?|serves?|obeys|reports to|loyal to|trains?|trained|teaches|taught|mentors?|follows|guards|paid by|sworn to|\w+s for')) {
    return TieType.serves;
  }
  if (has(r'trusts?|confides|helps?|helped|protects?|saves?|saved|likes?|\w+s with|close to|allied')) return TieType.friend;
  return TieType.met;
}
