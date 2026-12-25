// Portraits drawn from words.
//
// Nobody wants to design an avatar while reading. So a portrait starts from
// the name (the same name always gets the same face) and then follows what
// you write: "red hair" turns the hair red, "old wizard" brings a grey beard
// and a pointed hat. Anything can be changed by hand afterwards.

import 'model.dart';

enum Hair { bald, crop, side, bob, long, curls, bun, spikes, braids, fringe, waves }

enum Beard { none, stubble, short, long, moustache, goatee }

enum Head { none, crown, pointed, hood, helmet, cap, topHat, bonnet, circlet }

enum Extra { none, glasses, patch, scar, mask }

enum Shape { oval, round, long, square, heart }

/// What a place or a thing is drawn as.
enum Sign {
  house, castle, trees, mountain, ship, town, inn, island, cave, water, //
  ring, sword, book, gem, key, cup, letter, star, crest,
}

const hairNames = ['Black', 'Brown', 'Red', 'Blond', 'Grey', 'White', 'Blue', 'Green'];
const skinNames = ['Sand', 'Rose', 'Clay', 'Umber', 'Night', 'Chalk', 'Moss', 'Slate'];

class Look {
  const Look({
    required this.seed,
    required this.skin,
    required this.hairColor,
    required this.hair,
    required this.beard,
    required this.head,
    required this.extra,
    required this.shape,
    required this.ears,
    required this.clothes,
    required this.eyes,
    required this.mouth,
    required this.nose,
    required this.sign,
    required this.dead,
    required this.old,
  });

  final int seed, skin, hairColor, clothes, eyes, mouth, nose;
  final Hair hair;
  final Beard beard;
  final Head head;
  final Extra extra;
  final Shape shape;
  final bool ears, dead, old;
  final Sign sign;

  String get key => '$seed.$skin.$hairColor.${hair.index}.${beard.index}.${head.index}.'
      '${extra.index}.${shape.index}.$ears.$clothes.$eyes.$mouth.$nose.${sign.index}.$dead.$old';
}

int hashName(String s) {
  var h = 0x811c9dc5;
  for (final c in s.trim().toLowerCase().codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0x7fffffff;
  }
  // Stir, so names that differ by one letter don't look like twins.
  h ^= h >> 13;
  h = (h * 0x5bd1e995) & 0x7fffffff;
  return h ^ (h >> 15);
}

bool _has(String t, String pattern) => RegExp('\\b(?:$pattern)\\b').hasMatch(t);

Look lookFor(Person p, {String words = '', bool dead = false}) =>
    buildLook(p.name, p.kind, '${p.about} $words', p.look, dead: dead);

Look buildLook(String name, Kind kind, String words, Map<String, int> picked,
    {bool dead = false}) {
  final h = hashName(name.isEmpty ? '?' : name);
  int from(int shift, int n) => (h >> shift) % n;
  final t = ' ${name.toLowerCase()} ${words.toLowerCase()} ';

  final old = _has(t, 'old|elderly|ancient|aged|wizened|grandfather|grandmother|wrinkled');

  // Hair colour.
  const natural = [0, 1, 1, 0, 2, 3, 1, 0];
  var hairColor = natural[from(3, natural.length)];
  if (old) hairColor = 4;
  const hairWord = '(?:hair|haired|beard|bearded|curls|locks|braids?|mane)';
  bool hairIs(String c) =>
      RegExp('\\b(?:$c)[ -](?:\\w+[ -]){0,2}$hairWord').hasMatch(t) ||
      RegExp('$hairWord (?:is|was|like) (?:\\w+ )?(?:$c)\\b').hasMatch(t);
  if (hairIs('black|dark|raven')) hairColor = 0;
  if (hairIs('brown|chestnut|auburn')) hairColor = 1;
  if (hairIs('red|ginger|copper|fiery') || _has(t, 'ginger|redhead')) hairColor = 2;
  if (hairIs('blonde?|golden|gold|yellow|fair|sandy') || _has(t, 'blonde?')) hairColor = 3;
  if (hairIs('grey|gray|silver')) hairColor = 4;
  if (hairIs('white|snowy')) hairColor = 5;
  if (hairIs('blue')) hairColor = 6;
  if (hairIs('green')) hairColor = 7;

  // Skin: paper colours picked by name, not a guess about anyone.
  var skin = from(6, 4);
  if (_has(t, 'pale|vampire|ghost|albino|undead')) skin = 5;
  if (_has(t, 'orc|orcs|goblin|troll')) skin = 6;
  if (_has(t, 'robot|android|statue|stone')) skin = 7;
  if (_has(t, '(?:dark|black|brown)[ -]skin(?:ned)?')) skin = 4;

  const everyday = [
    Hair.crop, Hair.side, Hair.bob, Hair.long, Hair.curls, Hair.bun, //
    Hair.fringe, Hair.waves, Hair.side, Hair.spikes, Hair.crop,
  ];
  // "Reen's sister" or "a man with a scar" says a little about hair too.
  // Nothing said, nothing assumed.
  final title = name.toLowerCase();
  final mister = _has(title, 'mr|sir|lord|king|prince|father|uncle|brother');
  final missus = _has(title, 'mrs|miss|ms|lady|queen|princess|mother|aunt|sister|madame');
  final he = mister || !missus && _has(t, 'he|him|man|boy|brother|father|son|husband|uncle|grandfather|king|prince|lord|gentleman|mr|guy|dad');
  final she = missus ||
      !mister && _has(t, 'she|her|woman|girl|sister|mother|daughter|wife|aunt|grandmother|queen|princess|lady|mrs|miss|ms|mum|mom');
  const his = [Hair.crop, Hair.side, Hair.curls, Hair.spikes, Hair.crop, Hair.side, Hair.waves];
  const hers = [Hair.bob, Hair.long, Hair.bun, Hair.waves, Hair.curls, Hair.fringe, Hair.braids];
  final some = he == she ? everyday : (he ? his : hers);
  var hair = some[from(9, some.length)];
  if (_has(t, 'short[ -]hair(?:ed)?|hair (?:\\w+ )?short|cropped|soldier|scruffy boy')) hair = Hair.crop;
  if (_has(t, 'curly|curls|frizzy')) hair = Hair.curls;
  if (_has(t, 'long[ -](?:\\w+[ -]){0,2}(?:hair|haired|locks)')) hair = Hair.long;
  if (_has(t, 'elf|elves|elven|half-elven|elvish')) hair = Hair.long;
  if (_has(t, 'braids?|braided|plaits?')) hair = Hair.braids;
  if (_has(t, 'spiky|messy|untidy|scruffy|wild hair')) hair = Hair.spikes;
  if (_has(t, 'bun')) hair = Hair.bun;
  if (_has(t, 'bald|hairless|shaved head|shaven')) hair = Hair.bald;

  var beard = Beard.none;
  if (_has(t, 'stubble|unshaven|scruffy man|grizzled')) beard = Beard.stubble;
  if (_has(t, 'moustache|mustache|moustached')) beard = Beard.moustache;
  if (_has(t, 'goatee')) beard = Beard.goatee;
  if (_has(t, 'beard|bearded')) beard = Beard.short;
  if (_has(t, 'dwarf|dwarves|dwarven|wizard|long (?:\\w+ ){0,2}beard')) beard = Beard.long;
  if (_has(t, 'beardless|no beard|clean-shaven')) beard = Beard.none;

  var head = Head.none;
  if (_has(t, 'cap|driver|worker|miner|gardener')) head = Head.cap;
  if (_has(t, 'thief|assassin|ranger|rogue|hooded|cloaked|monk|rider|riders|nazg[uû]l|wraith|spy')) {
    head = Head.hood;
  }
  if (_has(t, 'soldier|knight|guard|warrior|helmet|captain of the guard')) head = Head.helmet;
  if (_has(t, 'gentleman|magician|banker|top hat')) head = Head.topHat;
  if (_has(t, 'bonnet|maid|nurse')) head = Head.bonnet;
  if (_has(t, 'wizard|witch|sorcerer|sorceress|mage')) head = Head.pointed;
  if (_has(t, 'half-elven|elf lord|elven lord|princess|prince|high lord')) head = Head.circlet;
  if (_has(t, 'king|queen|emperor|empress|crown|crowned|ruler')) head = Head.crown;
  if (RegExp(r"(?:king|queen|emperor)['’]s|(?:son|daughter|heir) (?:of|to) (?:the )?(?:king|queen|throne)")
      .hasMatch(t)) {
    head = Head.circlet;
  }

  var extra = Extra.none;
  if (_has(t, 'glasses|spectacles|bespectacled')) extra = Extra.glasses;
  if (_has(t, 'scar|scarred|scars')) extra = Extra.scar;
  if (_has(t, 'one[ -]eyed?|eyepatch|eye patch')) extra = Extra.patch;
  if (_has(t, 'masked|mask')) extra = Extra.mask;

  var shape = Shape.values[from(13, Shape.values.length)];
  if (_has(t, 'fat|stout|round|plump|dwarf|hobbit|chubby')) shape = Shape.round;
  if (_has(t, 'thin|gaunt|tall|lean|elf|skinny')) shape = Shape.long;
  if (_has(t, 'big|huge|strong|burly|giant')) shape = Shape.square;

  int pick(String k, int auto, int n) => (picked[k] ?? auto) % n;
  return Look(
    seed: h,
    skin: pick('skin', skin, skinNames.length),
    hairColor: pick('hairColor', hairColor, hairNames.length),
    hair: Hair.values[pick('hair', hair.index, Hair.values.length)],
    beard: Beard.values[pick('beard', beard.index, Beard.values.length)],
    head: Head.values[pick('head', head.index, Head.values.length)],
    extra: Extra.values[pick('extra', extra.index, Extra.values.length)],
    shape: Shape.values[pick('shape', shape.index, Shape.values.length)],
    ears: _has(t, 'elf|elves|elven|half-elven|goblin|orc|fairy|fae'),
    clothes: pick('clothes', from(17, 6), 6),
    eyes: from(20, 4),
    mouth: from(23, 5),
    nose: from(26, 3),
    sign: Sign.values[pick('sign', signFor(t, kind, h).index, Sign.values.length)],
    dead: dead,
    old: old,
  );
}

Sign signFor(String t, Kind kind, int h) {
  if (kind == Kind.thing) {
    if (_has(t, 'ring|bracelet|necklace')) return Sign.ring;
    if (_has(t, 'sword|knife|dagger|blade|axe|weapon|spear')) return Sign.sword;
    if (_has(t, 'book|map|journal|diary|scroll')) return Sign.book;
    if (_has(t, 'gem|stone|jewel|crystal|metal|gold|silver|atium')) return Sign.gem;
    if (_has(t, 'key|door|lock')) return Sign.key;
    if (_has(t, 'cup|goblet|drink|potion|poison')) return Sign.cup;
    if (_has(t, 'letter|note|message')) return Sign.letter;
    if (_has(t, 'house|clan|guild|council|company|army|order|crew')) return Sign.crest;
    return Sign.star;
  }
  if (_has(t, 'inn|tavern|pub|bar|pony')) return Sign.inn;
  if (_has(t, 'castle|fort|fortress|tower|keep|palace|stronghold|minas')) return Sign.castle;
  if (_has(t, 'forest|wood|woods|grove|jungle|tree')) return Sign.trees;
  if (_has(t, 'mountain|mountains|hill|peak|weathertop|volcano')) return Sign.mountain;
  if (_has(t, 'ship|boat|harbour|harbor|port')) return Sign.ship;
  if (_has(t, 'island|isle')) return Sign.island;
  if (_has(t, 'cave|mine|mines|underground|tunnels?|mining')) return Sign.cave;
  if (_has(t, 'river|lake|sea|ford|ocean')) return Sign.water;
  if (_has(t, 'city|town|village|capital|colony|kingdom')) return Sign.town;
  return const [Sign.house, Sign.town, Sign.house][h % 3];
}
