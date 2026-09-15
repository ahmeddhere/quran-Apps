import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/translation/data/quranenc_api.dart';

void main() {
  group('listEditions', () {
    test('parses key, title, language and direction', () async {
      final client = MockClient((request) async {
        expect(
          request.url,
          Uri.parse('https://quranenc.com/api/v1/translations/list'),
        );
        return http.Response(
          '{"translations":['
          '{"key":"english_saheeh","direction":"ltr",'
          '"language_iso_code":"en","title":"English - Saheeh"},'
          '{"key":"urdu_junagarhi","direction":"rtl",'
          '"language_iso_code":"ur","title":"Urdu - Junagarhi"}]}',
          200,
        );
      });

      final editions = await QuranEncApi(client: client).listEditions();

      expect(editions, hasLength(2));
      expect(editions.first.key, 'english_saheeh');
      expect(editions.first.language, 'English');
      expect(editions.first.isRtl, isFalse);
      expect(editions[1].isRtl, isTrue);
    });

    test('throws for a non-200', () async {
      final client = MockClient((_) async => http.Response('nope', 503));
      await expectLater(
        QuranEncApi(client: client).listEditions(),
        throwsA(isA<TranslationApiException>()),
      );
    });

    test('throws for an empty list', () async {
      final client = MockClient(
        (_) async => http.Response('{"translations":[]}', 200),
      );
      await expectLater(
        QuranEncApi(client: client).listEditions(),
        throwsA(isA<TranslationApiException>()),
      );
    });
  });

  group('getSurah', () {
    test('parses verses and normalises empty footnotes to null', () async {
      final client = MockClient((request) async {
        expect(
          request.url,
          Uri.parse(
            'https://quranenc.com/api/v1/translation/sura/english_saheeh/1',
          ),
        );
        return http.Response(
          '{"result":['
          '{"sura":"1","aya":"1","translation":"In the name of Allah",'
          '"footnotes":"a note"},'
          '{"sura":"1","aya":"2","translation":"All praise","footnotes":""}]}',
          200,
        );
      });

      final ayahs = await QuranEncApi(
        client: client,
      ).getSurah('english_saheeh', 1);

      expect(ayahs, hasLength(2));
      expect(ayahs.first.ayah, 1);
      expect(ayahs.first.footnotes, 'a note');
      expect(ayahs[1].footnotes, isNull);
    });

    test('throws when malformed', () async {
      final client = MockClient((_) async => http.Response('not json', 200));
      await expectLater(
        QuranEncApi(client: client).getSurah('x', 1),
        throwsA(isA<TranslationApiException>()),
      );
    });
  });
}
