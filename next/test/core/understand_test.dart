import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/ui/faces_page.dart';
import 'package:syl_next/core/looks.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/understand.dart';

Person _p(String name, {List<String> aka = const []}) =>
    Person(id: name.toLowerCase(), world: 'w', name: name, aliases: [...aka], bookId: 'b', chapter: 1);

String _ties(Reading r) => [for (final t in r.ties) '${t.a.name} -${t.type.name}:${t.label}-> ${t.b.name}'].join('; ');
Set<String> _names(Reading r) => {for (final w in r.people) w.name};

void main() {
  test('lower-case names and old @ signs both work', () {
    // "@vin" used to vanish without a word.
    expect(_names(understand('@vin meets @kelsier', const [])), {'Vin', 'Kelsier'});
    expect(_names(understand("vin joins kelsier's crew", const [])), {'Vin', 'Kelsier'});
  });

  test('says who is what to whom', () {
    expect(_ties(understand("vin is reen's sister", const [])), 'Vin -family:sister-> Reen');
    expect(_ties(understand('Vin works for Camon', const [])), 'Vin -serves:works for-> Camon');
    expect(_ties(understand("Vin doesn't trust Dockson", const [])), 'Vin -enemy:distrusts-> Dockson');
    expect(_ties(understand('Legolas and Gimli are friends now', const [])), contains('friend'));
    expect(_ties(understand('Frodo falls out with Boromir', const [])), 'Frodo -enemy:fell out with-> Boromir');
  });

  test('a description belongs to the person it is typed for', () {
    final r = understand("street thief, red hair, reen's sister, works for camon", const [], subject: 'Vin');
    expect(_ties(r), 'Vin -family:sister-> Reen; Vin -serves:works for-> Camon');
    expect(_names(r), {'Vin', 'Reen', 'Camon'});
  });

  test('knows people already on the map, by any of their names', () {
    final r = understand('strider hates ferny', [_p('Aragorn', aka: ['Strider']), _p('Bill Ferny', aka: ['Ferny'])]);
    expect(r.people.every((w) => !w.isNew), isTrue);
    expect(_ties(r), 'Aragorn -enemy:hates-> Bill Ferny');
  });

  test('new names, deaths, and lines about nobody', () {
    final r = understand('Strider is really Aragorn', [_p('Strider')]);
    expect(r.aliases.single.name, 'Aragorn');
    expect(understand('Boromir dies', [_p('Boromir')]).people.single.died, isTrue);
    expect(understand('great chapter, loved it', const []).people, isEmpty);
    expect(understand('', const []).people, isEmpty);
  });

  test('every word in the guide to faces really changes a face', () {
    for (final (_, _, row) in faceWords) {
      for (final w in row) {
        final changes = ['Vin', 'Kelsier', 'Sazed', 'Breeze'].any((n) =>
            buildLook(n, Kind.person, w, const {}).key != buildLook(n, Kind.person, '', const {}).key);
        expect(changes, isTrue, reason: w);
      }
    }
    expect(buildLook('Vin', Kind.person, 'Vin cut her hair short', const {}).hair, Hair.crop);
  });
}
