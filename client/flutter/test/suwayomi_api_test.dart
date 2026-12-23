import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:manga_kan/src/data/suwayomi_api.dart';

void main() {
  group('SuwayomiApi', () {
    test('uses the GraphQL endpoint and parses source identifiers as strings', () async {
      late http.Request captured;
      final api = SuwayomiApi(
        serverUrl: 'http://localhost:4567/',
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode({
              'data': {
                'sources': {
                  'nodes': [
                    {
                      'id': '524579092615598717',
                      'name': 'Example',
                      'lang': 'en',
                      'displayName': 'Example (EN)',
                      'supportsLatest': true,
                    }
                  ]
                }
              }
            }),
            200,
          );
        }),
      );

      final sources = await api.getSources();

      expect(captured.url.path, '/api/graphql');
      expect(captured.method, 'POST');
      expect(sources, hasLength(1));
      expect(sources.single.id, '524579092615598717');
      expect(sources.single.displayName, 'Example (EN)');
      expect(sources.single.supportsLatest, isTrue);
      api.close();
    });

    test('surfaces GraphQL errors instead of treating them as empty data', () async {
      final api = SuwayomiApi(
        serverUrl: 'https://reader.example',
        client: MockClient((_) async => http.Response(
          jsonEncode({
            'errors': [
              {'message': 'Authentication required'}
            ],
          }),
          200,
        )),
      );

      await expectLater(
        api.getSources(),
        throwsA(isA<SuwayomiApiException>().having(
          (error) => error.message,
          'message',
          contains('Authentication required'),
        )),
      );
      api.close();
    });

    test('resolves chapter page paths against the configured server', () async {
      final api = SuwayomiApi(
        serverUrl: 'http://localhost:4567/base/',
        client: MockClient((_) async => http.Response(
          jsonEncode({
            'data': {
              'fetchChapterPages': {
                'pages': ['/api/v1/manga/42/chapter/5/page/0']
              }
            }
          }),
          200,
        )),
      );

      final pages = await api.getChapterPages(5);
      expect(
        pages.single,
        'http://localhost:4567/api/v1/manga/42/chapter/5/page/0',
      );
      api.close();
    });
  });
}
