// Lists of characters, written the ways people write them.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/cast_list.dart';

void main() {
  test('columns with bars, headings and connections', () {
    final raw = File('test/fixtures/cast_pipes.txt').readAsStringSync();
    final l = readCastList(raw);
    expect((l.title, l.chapters), ('The Salt Meridian', 60));
    expect(l.unread, isEmpty);
    expect(l.onlyInTies, isEmpty);
    expect(l.convincing, isTrue);
    // Everything in the file, compared cell by cell.
    final rows = raw.split('PEOPLE')[1].split('CONNECTIONS')[0].trim().split('\n').skip(1);
    expect([for (final p in l.people) '${p.name} | ${p.group} | ${p.chapter} | ${p.about}'], [for (final r in rows) r.trim()]);
    final ties = raw.split('CONNECTIONS')[1].trim().split('\n');
    expect([for (final t in l.ties) '${t.a} - ${t.b}: ${t.label}'], [for (final r in ties) r.trim()]);
    expect((l.people.length, l.ties.length, l.groups.length), (80, 81, 8));
  });

  test('a spreadsheet, columns in another order', () {
    final l = readCastList('Faction,Character,Notes,First seen\n'
        'Crew,Vin,"thief, red hair",1\nCrew,Kelsier,"scarred, smiles",Ch. 2\nNobles,Elend Venture,reads at balls,9\n\n'
        'From,To,Relationship\nKelsier,Vin,mentor\nVin,Elend,in love with\nVin,Marsh,met');
    expect([for (final p in l.people) (p.name, p.group, p.about, p.chapter)], [
      ('Vin', 'Crew', 'thief, red hair', 1),
      ('Kelsier', 'Crew', 'scarred, smiles', 2),
      ('Elend Venture', 'Nobles', 'reads at balls', 9),
      ('Marsh', '', '', null),
    ]);
    expect([for (final t in l.ties) (t.a, t.b, t.label)],
        [('Kelsier', 'Vin', 'mentor'), ('Vin', 'Elend Venture', 'in love with'), ('Vin', 'Marsh', 'met')]);
    expect(l.onlyInTies, ['Marsh']);
    expect(l.unread, isEmpty);
  });

  test('notes with bullets and group headings', () {
    final l = readCastList('# Pride and Prejudice\n\n## The Bennets\n- **Elizabeth Bennet** - quick, dark eyes (ch 1)\n'
        '- Jane Bennet: the eldest, kind\n- Mr. Bennet, ch. 1, hides in his library\n\n## Netherfield\n* Mr. Darcy — tall, proud, chapter 3\n* Mr. Bingley\n\n'
        '## Relationships\n- Elizabeth and Jane: sisters\n- Darcy loves Elizabeth\n- Mr. Bingley -> Jane: in love with\n- Jane is Elizabeth\'s sister\n- something nobody can read');
    expect(l.title, 'Pride and Prejudice');
    expect([for (final p in l.people) (p.name, p.group, p.about, p.chapter)], [
      ('Elizabeth Bennet', 'The Bennets', 'quick, dark eyes', 1),
      ('Jane Bennet', 'The Bennets', 'the eldest, kind', null),
      ('Mr. Bennet', 'The Bennets', 'hides in his library', 1),
      ('Mr. Darcy', 'Netherfield', 'tall, proud', 3),
      ('Mr. Bingley', 'Netherfield', '', null),
    ]);
    expect([for (final t in l.ties) (t.a, t.b, t.label)], [
      ('Elizabeth Bennet', 'Jane Bennet', 'sisters'),
      ('Mr. Darcy', 'Elizabeth Bennet', 'loves'),
      ('Mr. Bingley', 'Jane Bennet', 'in love with'),
      ('Jane Bennet', 'Elizabeth Bennet', 'sister'),
    ]);
    expect(l.unread, ['- something nobody can read']);
  });

  test('the front of a play, bare names, and a table without headings', () {
    final play = readCastList('Dramatis Personae\nHAMLET, Prince of Denmark\nCLAUDIUS, King of Denmark, uncle to Hamlet\nOPHELIA, daughter to Polonius');
    expect([for (final p in play.people) p.name], ['HAMLET', 'CLAUDIUS', 'OPHELIA']);
    expect(play.people[1].about, 'King of Denmark, uncle to Hamlet');
    expect([for (final p in readCastList('Vin\nKelsier\nDockson\nLord Ruler').people) p.name], ['Vin', 'Kelsier', 'Dockson', 'Lord Ruler']);
    final bare = readCastList('Ned\tStark\tlord\t1\nArya\tStark\tsword, short hair\t1\nTyrion\tLannister\treads\t1\nCersei\tLannister\tqueen\t4\nJon\tStark\tcurly hair\t1');
    expect((bare.people[3].name, bare.people[3].group, bare.people[3].about, bare.people[3].chapter), ('Cersei', 'Lannister', 'queen', 4));
  });

  test('two people who share a name are never mixed up', () {
    final l = readCastList('Characters\nTomas Venn | 1\nTomas Miro | 27\nRosa Miro | 26\nConnections\nTomas - Rosa: married\nTomas Miro - Rosa: married');
    expect([for (final t in l.ties) (t.a, t.b)], [('Tomas Miro', 'Rosa Miro')]);
    expect(l.unread, ['Tomas - Rosa: married']);
    expect(l.people.length, 3);
  });

  test('a story is not a list, and rubbish does no harm', () {
    expect(readCastList('The rain had stopped when Marla came in.\nShe sat down, and Tobin looked at her.\nNobody spoke for a while: it was late.').convincing, isFalse);
    for (final s in ['', '   \n\n', '|||', ',,,\n,,,', 'PEOPLE\nCONNECTIONS\n', '-', '"', 'Name | Group\n', '\u0000\u0001', 'A - A: self']) {
      expect(readCastList(s).convincing, isFalse, reason: s);
    }
  });
}
