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

/// True for "hates", "works for", "in love with": said as "a [label] b".
bool isPhrase(String label) {
  final l = label.trim().toLowerCase();
  if (l.isEmpty) return false;
  final last = l.split(' ').last;
  if (relationNouns.containsKey(last) || last == 'nibling') return false;
  final first = l.split(' ').first;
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
  if (titles.contains(parts.first.toLowerCase().replaceAll('.', ''))) return name;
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
  if (isPhrase(l)) {
    if (meIsA) return '${_cap(l)} ${shortName(other)}';
    return '${shortName(other)} ${_low(l)} ${shortName(me)}';
  }
  // A noun: a is b's label.
  if (!meIsA) return _cap(l);
  final inv = _inverse[l.toLowerCase()];
  if (inv != null) {
    return _cap(inv == 'nibling' ? 'niece or nephew' : inv);
  }
  return '${shortName(me)} is their $l';
}

String _low(String l) => switch (l.split(' ').first.toLowerCase()) {
      'in' || 'loyal' || 'friends' || 'married' || 'engaged' || 'afraid' || 'jealous' ||
      'related' || 'at' || 'from' || 'born' || 'close' || 'part' || 'on' => 'is $l',
      _ => l,
    };

/// The whole tie as a sentence: "Vin is Reen's sister", "Vin hates Camon".
String tieSentence(String label, String a, String b) {
  final l = label.trim();
  if (l.isEmpty) return '$a and $b know each other';
  if (isPhrase(l)) return '$a ${_low(l)} $b';
  if (l == 'family') return '$a and $b are family';
  return "$a is $b's $l";
}
