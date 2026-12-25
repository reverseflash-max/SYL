// Connections in the reader's own words, said back as sentences.

import 'package:flutter_test/flutter_test.dart';
import 'package:syl_next/core/model.dart';
import 'package:syl_next/core/relations.dart';

void main() {
  test('any words make a proper sentence, from either side', () {
    for (final (label, type, sentence, onA, onB) in const [
      ('mother and son', TieType.family, 'Ann and Bob are mother and son', 'Son', 'Mother'),
      ('mother and estranged son', TieType.family, 'Ann and Bob are mother and estranged son', 'Estranged son', 'Mother'),
      ('married', TieType.love, 'Ann and Bob are married', 'Married', 'Married'),
      ('duelling rivals', TieType.enemy, 'Ann and Bob are duelling rivals', 'Duelling rivals', 'Duelling rivals'),
      ('lovers, secret', TieType.love, 'Ann and Bob are lovers, secret', 'Lovers, secret', 'Lovers, secret'),
      ('betrothed to', TieType.love, 'Ann is betrothed to Bob', 'Betrothed to Bob', 'Ann is betrothed to Bob'),
      ('is owed money by', TieType.met, 'Ann is owed money by Bob', 'Is owed money by Bob', 'Ann is owed money by Bob'),
      ('secretly paid by', TieType.serves, 'Ann is secretly paid by Bob', 'Secretly paid by Bob', 'Ann is secretly paid by Bob'),
      ('shares records with, unaware', TieType.friend, 'Ann shares records with Bob, unaware', 'Shares records with Bob, unaware', 'Ann shares records with Bob, unaware'),
      ('trained him', TieType.serves, 'Ann trained Bob', 'Trained Bob', 'Ann trained Bob'),
      ('mentors', TieType.serves, 'Ann mentors Bob', 'Mentors Bob', 'Ann mentors Bob'),
      ('spies on', TieType.enemy, 'Ann spies on Bob', 'Spies on Bob', 'Ann spies on Bob'),
      ('makes bottles for her paints', TieType.serves, 'Ann and Bob: makes bottles for her paints', 'Makes bottles for her paints', 'Ann and Bob: makes bottles for her paints'),
      ('sister', TieType.family, "Ann is Bob's sister", 'Sibling', 'Sister'),
      ('friend and mentor', TieType.friend, "Ann is Bob's friend and mentor", 'Ann is their friend and mentor', 'Friend and mentor'),
      ('hates', TieType.enemy, 'Ann hates Bob', 'Hates Bob', 'Ann hates Bob'),
    ]) {
      expect(tieTypeFor(label), type, reason: label);
      expect(tieSentence(label, 'Ann', 'Bob'), sentence);
      expect(tieLine(label, meIsA: true, me: 'Ann', other: 'Bob'), onA);
      expect(tieLine(label, meIsA: false, me: 'Bob', other: 'Ann'), onB);
    }
  });

  test('the arrow points at whoever is in charge', () {
    for (final l in ['commands', 'mentors', 'boss', 'trains', 'master and servant']) {
      expect(firstLeads(l), isTrue, reason: l);
    }
    for (final l in ['works for', 'reports to', 'servant', 'trained by', 'servant and master', 'secretly paid by']) {
      expect(firstLeads(l), isFalse, reason: l);
    }
  });

  test('short names', () {
    for (final (name, short) in const [
      ('Mara Venn', 'Mara'), ('Captain Ilya Sorin', 'Captain Ilya'), ('Lady Mireille Vale', 'Lady Mireille'), ('Old Fen', 'Old Fen'), //
      ('Mr. Charles Bingley', 'Mr. Charles Bingley'), ('Lord Ruler', 'Lord Ruler'), ('Queen of the Andals', 'Queen of the Andals'),
    ]) {
      expect(shortName(name), short);
    }
  });
}
