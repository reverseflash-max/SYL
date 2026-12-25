// Open Library and Wikidata as the app sees them, without the network.

import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Client fakeLibrary() => MockClient((r) async {
      http.Response json(Object j) => http.Response(jsonEncode(j), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      final q = r.url.queryParameters;
      if (r.url.host == 'covers.openlibrary.org') {
        return http.Response.bytes(File('web/icons/Icon-192.png').readAsBytesSync(), 200);
      }
      if (r.url.path == '/search.json') {
        return json({
          'docs': [
            {'key': '/works/OL1W', 'title': 'Notes on the Final Empire', 'author_name': ['Nobody']},
            {'key': '/works/OL2W', 'title': 'The Final Empire', 'author_name': ['Brandon Sanderson'], 'first_publish_year': 2006, 'cover_i': 77},
            {'key': '/works/OL3W', 'title': 'The Final Empire', 'author_name': ['Brandon Sanderson'], 'cover_i': 78},
          ]
        });
      }
      if (r.url.path == '/works/OL2W/editions.json') {
        return json({
          'entries': [
            {
              'languages': [{'key': '/languages/fre'}],
              'table_of_contents': [for (var i = 1; i < 30; i++) {'title': '$i. Le chapitre'}],
            },
            {
              'languages': [{'key': '/languages/eng'}],
              'table_of_contents': [
                {'title': 'Prologue'},
                {'title': 'PART ONE: THE SURVIVOR'},
                for (final c in ['Ash', 'Mist', 'Coins', 'Copper', 'Tin', 'Iron'].indexed) {'label': '${c.$1 + 1}', 'title': c.$2},
              ]
            },
          ]
        });
      }
      if (q['list'] == 'search') {
        return json({
          'query': {
            'search': [
              {'title': 'Q10'}
            ]
          }
        });
      }
      if (q['ids'] == 'Q10') {
        return json({
          'entities': {
            'Q10': {
              'claims': {
                'P179': [
                  {
                    'mainsnak': {'datavalue': {'value': {'id': 'Q20'}}},
                    'qualifiers': {'P1545': [{'datavalue': {'value': '1'}}]},
                  }
                ]
              }
            }
          }
        });
      }
      if (q['ids']!.startsWith('Q20')) {
        return json({
          'entities': {
            'Q20': {'labels': {'en': {'value': 'Mistborn'}}}
          }
        });
      }
      return http.Response('not found', 404);
    });
