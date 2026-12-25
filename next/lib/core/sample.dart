// Two books on the shelf to try SYL with.
//
// The Fellowship of the Ring is a map someone has been keeping for fourteen
// chapters, in their own words. Pride and Prejudice comes with its full text
// (public domain) and is only three chapters in, so you can finish a chapter
// and watch SYL find the people in it.

import 'model.dart';

Library sampleLibrary({DateTime? now}) {
  final today = now ?? DateTime.now();
  DateTime ago(int d, [int hour = 21]) => DateTime(today.year, today.month, today.day - d, hour, 20);

  final lotr = Book(
    id: 's_fellowship',
    title: 'The Fellowship of the Ring',
    author: 'J. R. R. Tolkien',
    chapters: 22,
    chapter: 14,
    hue: 2,
    sample: true,
    lastOpenedAt: ago(1),
    addedAt: ago(26),
  );
  final pride = Book(
    id: 's_pride',
    title: 'Pride and Prejudice',
    author: 'Jane Austen',
    chapters: 61,
    chapter: 2,
    hue: 4,
    hasText: true,
    textAsset: 'assets/books/pride-and-prejudice.txt.gz',
    sample: true,
    lastOpenedAt: ago(3),
    addedAt: ago(4),
  );
  Book done(String id, String title, String author, int chapters, int month, int hue, int rating) => Book(
        id: id, title: title, author: author, chapters: chapters, chapter: chapters, hue: hue, sample: true, //
        status: BookStatus.finished, rating: rating, finishedAt: DateTime(today.year, month, 11, 23), addedAt: DateTime(today.year, month, 1),
      );
  final books = [
    lotr,
    pride,
    done('s_hobbit', 'The Hobbit', 'J. R. R. Tolkien', 19, 3, 3, 5),
    done('s_dracula', 'Dracula', 'Bram Stoker', 27, 6, 1, 4),
    done('s_alice', "Alice's Adventures in Wonderland", 'Lewis Carroll', 12, 8, 0, 4),
    done('s_treasure', 'Treasure Island', 'Robert Louis Stevenson', 34, 10, 5, 5),
  ].where((b) => b.finishedAt == null || b.finishedAt!.isBefore(today)).toList();

  final people = <Person>[], ties = <Tie>[], notes = <Note>[];
  var seq = 0;

  Person p(String id, String name, int ch, String about,
      {String group = '', List<String> aka = const [], Kind kind = Kind.person, int? died, Map<String, int>? look, Book? book}) {
    final b = book ?? lotr;
    final x = Person(
      id: 's_$id', world: b.world, name: name, aliases: [...aka], about: about, group: group, kind: kind, //
      bookId: b.id, chapter: ch, diedBook: died == null ? null : b.id, diedChapter: died, look: look, editedAt: ago(2),
      metAt: b.finishedAt?.subtract(Duration(days: b.chapters! - ch)) ?? (b == pride ? ago(4) : ago(26 - ch * 25 ~/ 14)),
    );
    people.add(x);
    return x;
  }

  void t(String a, String b, List<(int, TieType, String)> states, {Book? book}) {
    ties.add(Tie(id: 's_t${seq++}', a: 's_$a', b: 's_$b', editedAt: ago(2), states: [
      for (final s in states) TieState(bookId: (book ?? lotr).id, chapter: s.$1, type: s.$2, label: s.$3)
    ]));
  }

  void n(int ch, String text, List<String> who, {Book? book}) {
    final at = ago(26 - ch).add(Duration(minutes: seq));
    notes.add(Note(id: 's_n${seq++}', bookId: (book ?? lotr).id, chapter: ch, text: text,
        people: [for (final w in who) 's_$w'], createdAt: at, editedAt: at));
  }

  const f = TieType.family, l = TieType.love, fr = TieType.friend, s = TieType.serves, e = TieType.enemy, m = TieType.met;

  // The Shire
  p('bilbo', 'Bilbo Baggins', 1, 'Eccentric old hobbit, 111 today. Found the Ring years ago. White curly hair', group: 'The Shire', look: {'head': 0, 'skin': 0});
  p('frodo', 'Frodo Baggins', 1, 'Young hobbit with brown curls. Inherits Bag End, and the Ring', group: 'The Shire', look: {'hair': 5, 'head': 0, 'skin': 0});
  p('sam', 'Samwise Gamgee', 1, "Frodo's gardener. Blond, loyal, eats well", aka: ['Sam'], group: 'The Shire', look: {'hair': 1, 'hairColor': 3, 'head': 0, 'skin': 2});
  p('gaffer', 'Gaffer Gamgee', 1, 'Old gardener in a cap, bald, full of opinions', group: 'The Shire', look: {'hair': 0, 'head': 5, 'skin': 2});
  p('merry', 'Merry Brandybuck', 1, 'Hobbit. The organised one. Red hair', aka: ['Merry'], group: 'The Shire', look: {'hair': 2, 'hairColor': 2, 'skin': 1});
  p('pippin', 'Pippin Took', 3, 'Youngest of the hobbits, messy blond hair, always hungry', aka: ['Pippin'], group: 'The Shire', look: {'hair': 7, 'hairColor': 3, 'skin': 1});
  p('lobelia', 'Lobelia Sackville-Baggins', 1, 'Wants Bag End. Steals spoons. Wears a bonnet', aka: ['Lobelia'], group: 'The Shire', look: {'skin': 1});
  p('fatty', 'Fatty Bolger', 5, 'Stout hobbit. Stays behind to cover for them', group: 'The Shire', look: {'hair': 1, 'hairColor': 1, 'skin': 0});
  p('maggot', 'Farmer Maggot', 4, 'Farmer with a cap, big dogs, better mushrooms', aka: ['Maggot'], look: {'head': 5, 'beard': 2, 'skin': 3});

  // Wizards
  p('gandalf', 'Gandalf', 1, 'Old wizard with a long grey beard. Knows more than he says', aka: ['Mithrandir'], group: 'Wizards', look: {'skin': 0});
  p('saruman', 'Saruman', 2, 'White wizard, head of the order. White hair', group: 'Wizards', look: {'hairColor': 5, 'head': 0, 'hair': 4, 'skin': 1});
  p('radagast', 'Radagast', 14, 'Brown wizard, friend of birds. Brown beard', group: 'Wizards', look: {'hairColor': 1, 'skin': 2});

  // Bree and the road
  p('strider', 'Strider', 9, 'Weather-beaten ranger in a hood, dark hair, stubble. Heir to the throne of Gondor', aka: ['Aragorn'], group: 'The road', look: {'head': 3, 'beard': 1, 'hairColor': 0, 'skin': 0});
  p('butterbur', 'Barliman Butterbur', 9, 'Fat bald innkeeper. Forgets letters', aka: ['Butterbur'], group: 'Bree', look: {'hair': 0, 'beard': 4, 'hairColor': 2, 'skin': 1});
  p('ferny', 'Bill Ferny', 9, 'Sneering, moustache, sells information', aka: ['Ferny'], group: 'Bree', look: {'skin': 0});
  p('bree', 'The Prancing Pony', 9, 'Inn at Bree', kind: Kind.place, group: 'Bree', aka: ['Bree']);
  p('tom', 'Tom Bombadil', 6, 'Sings. The Ring does nothing to him. Red face, brown beard, blue coat', aka: ['Tom'], group: 'Old Forest', look: {'head': 6, 'hairColor': 1, 'skin': 1});
  p('goldberry', 'Goldberry', 7, 'River-daughter with long golden hair', group: 'Old Forest', look: {'hair': 4, 'hairColor': 3, 'skin': 0});
  p('willow', 'Old Man Willow', 6, 'A tree. An angry one, in the forest', kind: Kind.place, group: 'Old Forest');

  // Rivendell
  p('elrond', 'Elrond', 12, 'Half-elven lord of Rivendell, dark hair', group: 'Rivendell', look: {'hairColor': 0, 'skin': 2});
  p('arwen', 'Arwen', 13, "Elf, long dark hair", group: 'Rivendell', look: {'hairColor': 0, 'hair': 4, 'head': 8, 'skin': 2});
  p('glorfindel', 'Glorfindel', 12, 'Elf lord with golden hair. Even the Riders avoid him', group: 'Rivendell', look: {'hairColor': 3, 'skin': 1});
  p('erestor', 'Erestor', 14, "Elf, Elrond's adviser", group: 'Rivendell', look: {'skin': 3});
  p('legolas', 'Legolas', 14, "Elf, son of the king of Mirkwood. Blond", group: 'The council', look: {'hairColor': 3, 'head': 0, 'skin': 0});
  p('gloin', 'Glóin', 13, "Old dwarf with a white beard. One of Bilbo's thirteen", aka: ['Gloin'], group: 'The council', look: {'hairColor': 5, 'beard': 3, 'head': 0, 'skin': 1});
  p('gimli', 'Gimli', 14, 'Dwarf with a red beard and a helmet', group: 'The council', look: {'hairColor': 2, 'head': 4, 'beard': 3, 'skin': 1});
  p('boromir', 'Boromir', 14, 'Warrior from Gondor, brown hair, big horn. Wants to use the Ring', group: 'The council', look: {'hairColor': 1, 'head': 0, 'beard': 5, 'hair': 10, 'skin': 0});
  p('gildor', 'Gildor', 3, 'Elf on the road. Kind, and no help at all', look: {'hairColor': 3, 'skin': 3});

  // The dark
  p('sauron', 'Sauron', 2, 'The Dark Lord. Made the Ring and wants it back. Masked, crowned', group: 'Mordor', look: {'extra': 4, 'head': 1, 'hair': 0, 'skin': 7});
  p('witch', 'The Black Captain', 11, 'Chief of the Riders. Crowned wraith, stabbed Frodo', group: 'Mordor', look: {'head': 1, 'extra': 4, 'hair': 4, 'hairColor': 5, 'skin': 5});
  p('riders', 'Black Riders', 3, 'Nine hooded riders who sniff', aka: ['Black Rider', 'the Nine'], group: 'Mordor', look: {'head': 3, 'extra': 4, 'skin': 7});
  p('gollum', 'Gollum', 2, 'Bald, pale thing that lived in a cave. Had the Ring for ages', aka: ['Sméagol'], look: {'hair': 0, 'skin': 6, 'shape': 2, 'head': 0});
  p('ring', 'The Ring', 1, 'The One Ring', kind: Kind.thing, aka: ['the Ring', 'One Ring']);

  // The past
  p('isildur', 'Isildur', 2, 'King who cut the Ring from Sauron and kept it', died: 2, group: 'Long ago', look: {'head': 1, 'beard': 2, 'hairColor': 0, 'skin': 0});
  p('gilgalad', 'Gil-galad', 11, 'Elf king', died: 11, group: 'Long ago', look: {'head': 1, 'hairColor': 5, 'skin': 3});
  p('deagol', 'Déagol', 2, 'Found the Ring in the river', died: 2, look: {'skin': 2});

  t('frodo', 'bilbo', [(1, f, 'heir')]);
  t('sam', 'frodo', [(1, s, 'gardener'), (5, fr, 'best friend')]);
  t('gaffer', 'sam', [(1, f, 'father')]);
  t('gaffer', 'bilbo', [(1, s, 'gardener')]);
  t('merry', 'frodo', [(1, f, 'cousin')]);
  t('pippin', 'frodo', [(3, f, 'cousin')]);
  t('merry', 'pippin', [(5, fr, 'best friend')]);
  t('lobelia', 'bilbo', [(1, e, 'hates')]);
  t('lobelia', 'frodo', [(1, e, 'hates')]);
  t('fatty', 'merry', [(5, fr, 'friend')]);
  t('maggot', 'frodo', [(4, e, 'chased'), (4, fr, 'friend')]);
  t('gandalf', 'bilbo', [(1, fr, 'old friend')]);
  t('gandalf', 'frodo', [(1, fr, 'mentor')]);
  t('gandalf', 'saruman', [(2, s, 'works for'), (14, e, 'prisoner')]);
  t('radagast', 'gandalf', [(14, fr, 'friend')]);
  t('saruman', 'sauron', [(14, s, 'works for')]);
  t('gandalf', 'butterbur', [(10, fr, 'friend')]);
  t('strider', 'gandalf', [(10, fr, 'old friend')]);
  t('strider', 'frodo', [(9, m, 'watches'), (10, fr, 'guide')]);
  t('butterbur', 'bree', [(9, m, 'runs')]);
  t('ferny', 'riders', [(10, s, 'spies for')]);
  t('strider', 'ferny', [(11, e, 'hates')]);
  t('tom', 'goldberry', [(7, l, 'husband')]);
  t('tom', 'frodo', [(6, fr, 'rescued')]);
  t('willow', 'merry', [(6, e, 'swallowed')]);
  t('tom', 'maggot', [(7, fr, 'friend')]);
  t('strider', 'arwen', [(13, l, 'in love with')]);
  t('arwen', 'elrond', [(13, f, 'daughter')]);
  t('elrond', 'strider', [(14, f, 'guardian')]);
  t('erestor', 'elrond', [(14, s, 'adviser')]);
  t('glorfindel', 'frodo', [(12, fr, 'rescued')]);
  t('glorfindel', 'elrond', [(12, s, 'works for')]);
  t('gildor', 'frodo', [(3, fr, 'helped')]);
  t('gimli', 'gloin', [(14, f, 'son')]);
  t('gloin', 'bilbo', [(13, fr, 'old friend')]);
  t('legolas', 'gimli', [(14, e, 'distrusts')]);
  t('boromir', 'strider', [(14, e, 'doubts')]);
  t('boromir', 'ring', [(14, m, 'wants')]);
  t('riders', 'frodo', [(3, e, 'hunts')]);
  t('witch', 'riders', [(11, s, 'leader')]);
  t('witch', 'frodo', [(11, e, 'stabbed')]);
  t('riders', 'sauron', [(3, s, 'slave')]);
  t('sauron', 'ring', [(2, m, 'made')]);
  t('gollum', 'ring', [(2, l, 'lost')]);
  t('gollum', 'bilbo', [(2, e, 'hates')]);
  t('gollum', 'deagol', [(2, e, 'killed')]);
  t('bilbo', 'ring', [(1, m, 'left')]);
  t('frodo', 'ring', [(1, m, 'carries')]);
  t('isildur', 'sauron', [(2, e, 'enemy')]);
  t('strider', 'isildur', [(10, f, 'descendant')]);
  t('gilgalad', 'sauron', [(11, e, 'killed by')]);

  n(1, 'Bilbo vanishes in the middle of his own birthday speech. Used the Ring. Gandalf is not amused.', ['bilbo', 'ring', 'gandalf']);
  n(1, 'Bilbo nearly keeps the Ring after all. Gandalf has to talk him out of it.', ['bilbo', 'ring', 'gandalf']);
  n(2, 'Gandalf throws the Ring in the fire and letters come up on it. It is THE Ring.', ['gandalf', 'ring']);
  n(2, "Sam gets caught listening under the window. His punishment is to go along. Best punishment ever.", ['sam']);
  n(3, 'A Black Rider sniffs along the road after Frodo. Never says what it wants.', ['riders', 'frodo']);
  n(4, 'Turns out Farmer Maggot was only ever scary because Frodo stole his mushrooms.', ['maggot', 'frodo']);
  n(5, 'The other hobbits knew about the Ring the whole time. Sam was their spy.', ['sam', 'merry', 'pippin']);
  n(6, 'Old Man Willow swallows Merry and Pippin. Tom Bombadil sings them out.', ['willow', 'merry', 'pippin', 'tom']);
  n(7, 'Tom puts the Ring on and nothing happens. Who IS he?', ['tom', 'ring']);
  n(9, "Frodo falls off a table and the Ring ends up on his finger. Whole inn sees it.", ['frodo', 'ring', 'bree']);
  n(10, "Butterbur forgot to post Gandalf's letter. It says to trust Strider, whose real name is Aragorn.", ['butterbur', 'gandalf', 'strider']);
  n(11, 'Weathertop. Frodo puts the Ring on and sees the Riders as they really are. The chief stabs him.', ['frodo', 'witch', 'riders']);
  n(12, 'Glorfindel puts Frodo on his horse. The river takes the Riders.', ['glorfindel', 'frodo', 'riders']);
  n(13, 'Bilbo is alive and well in Rivendell, writing songs.', ['bilbo']);
  n(14, 'Saruman has gone over. He locked Gandalf on top of his tower.', ['saruman', 'gandalf']);
  n(14, 'Boromir wants to use the Ring as a weapon. Everybody else says no.', ['boromir', 'ring']);
  n(14, 'Frodo says he will take it, though he does not know the way.', ['frodo', 'ring']);

  // Pride and Prejudice, two chapters in.
  void q(String id, String name, int ch, String about, {String group = '', List<String> aka = const [], Kind kind = Kind.person, Map<String, int>? look}) =>
      p(id, name, ch, about, group: group, aka: aka, kind: kind, look: look, book: pride);
  q('mrb', 'Mr. Bennet', 1, 'Dry, hides in his library. Grey hair', group: 'Longbourn', look: {'extra': 1, 'skin': 0});
  q('mrsb', 'Mrs. Bennet', 1, 'Must get five daughters married. Nerves. Bonnet', group: 'Longbourn', look: {'skin': 1});
  q('lizzy', 'Elizabeth Bennet', 1, "Father's favourite. Brown hair in a bun", aka: ['Lizzy', 'Elizabeth'], group: 'Longbourn', look: {'hair': 6, 'hairColor': 1, 'skin': 0});
  q('jane', 'Jane Bennet', 1, 'The eldest and the handsome one. Blonde', aka: ['Jane'], group: 'Longbourn', look: {'hair': 6, 'hairColor': 3, 'skin': 0});
  q('lydia', 'Lydia Bennet', 1, 'The youngest. Curly hair, loud', aka: ['Lydia'], group: 'Longbourn', look: {'skin': 1});
  q('bingley', 'Mr. Bingley', 1, 'Rich, single, new in the neighbourhood', aka: ['Bingley'], look: {'skin': 1});
  t('mrsb', 'mrb', [(1, l, 'wife')], book: pride);
  t('lizzy', 'mrb', [(1, f, 'daughter')], book: pride);
  t('jane', 'mrsb', [(1, f, 'daughter')], book: pride);
  t('lydia', 'mrsb', [(1, f, 'daughter')], book: pride);
  t('lizzy', 'jane', [(1, f, 'sister')], book: pride);
  t('mrb', 'bingley', [(2, m, 'visited')], book: pride);
  n(1, 'A rich single man has moved in. Mrs. Bennet has already planned the wedding.', ['bingley', 'mrsb'], book: pride);

  // The finished ones, for the year's group photo.
  void cast(String bookId, List<(String, int, String, int?)> list) {
    final b = books.where((x) => x.id == bookId).firstOrNull;
    if (b == null) return;
    for (final x in list) {
      p('${bookId}_${seq++}', x.$1, x.$2, x.$3, died: x.$4, book: b);
    }
    final mine = [for (final q in people) if (q.bookId == bookId) q.id.substring(2)];
    for (var i = 1; i < mine.length; i++) {
      t(mine[i], mine[i > 3 ? i ~/ 2 : 0], [(1, m, 'met')], book: b);
    }
  }

  cast('s_hobbit', [
    ('Bilbo', 1, 'Hobbit with brown curls who would rather be at home', null),
    ('Gandalf', 1, 'Old wizard, long grey beard, pointy hat', null),
    ('Thorin', 1, 'Dwarf king in exile, long black beard, crown', 18),
    ('Balin', 1, 'Old dwarf with a white beard, the kind one', null),
    ('Bombur', 1, 'Very fat dwarf, red beard', null),
    ('Kíli', 1, 'Young dwarf, blond beard', 18),
    ('Fíli', 1, 'Young dwarf, blond beard, his brother', 18),
    ('Gollum', 5, 'Bald pale thing in a cave. Riddles', null),
    ('Beorn', 7, 'Huge man, black beard, turns into a bear', null),
    ('Smaug', 12, 'Dragon. Bald, green skin. Vain', 14),
    ('Bard', 14, 'Grim, black hair, very good with a bow', null),
  ]);
  cast('s_dracula', [
    ('Count Dracula', 1, 'Pale vampire, white moustache, black clothes', 27),
    ('Jonathan Harker', 1, 'Solicitor. Brown hair that goes white', null),
    ('Mina Harker', 5, 'Brown hair in a bun. The clever one', null),
    ('Lucy Westenra', 5, 'Long blonde hair, three proposals in a day', 16),
    ('Dr. Seward', 5, 'Runs the asylum, glasses', null),
    ('Quincey Morris', 5, 'Texan, moustache, big hat', 27),
    ('Arthur Holmwood', 5, 'Lord, curly blond hair', null),
    ('Renfield', 5, 'Eats flies. Messy grey hair', 21),
    ('Van Helsing', 9, 'Professor, red hair, glasses', null),
  ]);
  cast('s_alice', [
    ('Alice', 1, 'Long blonde hair, curious', null),
    ('White Rabbit', 1, 'White hair, waistcoat, glasses, late', null),
    ('Caterpillar', 5, 'Blue hair. Smokes. Rude', null),
    ('The Duchess', 6, 'Bonnet and a baby that is a pig', null),
    ('Cheshire Cat', 6, 'Red hair. Mostly a grin', null),
    ('The Hatter', 7, 'Top hat, messy hair, always tea time', null),
    ('Queen of Hearts', 8, 'Queen, red hair, off with their heads', null),
    ('Mock Turtle', 9, 'Green skin, bald, weeping', null),
  ]);
  cast('s_treasure', [
    ('Jim Hawkins', 1, 'Cabin boy, messy brown hair', null),
    ('Billy Bones', 1, 'Old sailor with a scar, black hair', 3),
    ('Blind Pew', 3, 'Hooded, eyepatch', 5),
    ('Dr. Livesey', 1, 'White hair, neat, unafraid', null),
    ('Squire Trelawney', 6, 'Gentleman, top hat, talks too much', null),
    ('Long John Silver', 8, 'One leg, blond hair, a parrot', null),
    ('Captain Smollett', 9, 'Captain in a cap, moustache', null),
    ('Israel Hands', 10, 'Red beard, drunk, knife', 26),
    ('Ben Gunn', 15, 'Marooned. Wild hair, long grey beard, wants cheese', null),
  ]);

  // A year of evenings.
  final events = <ReadEvent>[];
  void nights(Book b, DateTime from, int chapters, List<int> gaps) {
    var c = 0, i = 0;
    var d = from;
    while (c < chapters) {
      final step = 1 + (i * 7 + chapters) % 3;
      final to = c + step > chapters ? chapters : c + step;
      if (!d.isAfter(today)) events.add(ReadEvent(bookId: b.id, from: c, to: to, at: DateTime(d.year, d.month, d.day, 22, i % 60)));
      c = to;
      d = d.add(Duration(days: gaps[i % gaps.length]));
      i++;
    }
  }

  for (final b in books) {
    if (b.finishedAt != null) nights(b, b.finishedAt!.subtract(Duration(days: b.chapters! + 8)), b.chapters!, const [1, 1, 2, 1, 3, 1]);
  }
  nights(lotr, ago(25), 14, const [1, 3, 2, 2, 4]);
  nights(pride, ago(4), 2, const [1]);

  return Library(books: books, people: people, ties: ties, notes: notes, events: events);
}
