// The rooms service client: what it posts, the ticket it reads back, and
// each failure turned into the error the person is shown.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_app/features/subac/group/group_subac_rooms_client.dart';

void main() {
  const ticket = {'code': 'K7M2QX', 'url': 'wss://lk.example', 'token': 'jwt'};

  GroupSubacRoomsClient clientAnswering(
    http.Response Function(http.Request request) answer,
  ) => GroupSubacRoomsClient(
    client: MockClient((request) async => answer(request)),
    baseUrl: 'https://example.org/subac',
  );

  test(
    'create posts the name under the base path and reads the ticket',
    () async {
      late http.Request seen;
      final client = clientAnswering((r) {
        seen = r;
        return http.Response(jsonEncode(ticket), 201);
      });
      final t = await client.create('Axmed');
      expect(seen.method, 'POST');
      expect(seen.url.toString(), 'https://example.org/subac/rooms');
      expect(jsonDecode(seen.body), {'name': 'Axmed'});
      expect(t, (code: 'K7M2QX', url: 'wss://lk.example', token: 'jwt'));

      await client.create('Axmed', maxMembers: 4);
      expect(jsonDecode(seen.body), {'name': 'Axmed', 'max_members': 4});
    },
  );

  test('join normalises the code into the path', () async {
    late http.Request seen;
    final client = clientAnswering((r) {
      seen = r;
      return http.Response(jsonEncode(ticket), 200);
    });
    await client.join(' k7m-2qx ', 'Cali');
    expect(seen.url.path, '/subac/rooms/K7M2QX/join');
    expect(jsonDecode(seen.body), {'name': 'Cali'});
  });

  Future<GroupSubacRoomsError> errorFor(http.Response response) async {
    final client = clientAnswering((_) => response);
    try {
      await client.join('ABC123', 'Cali');
    } on GroupSubacRoomsException catch (e) {
      return e.error;
    }
    fail('expected an error');
  }

  test('each failure becomes the right error', () async {
    expect(
      await errorFor(http.Response('', 404)),
      GroupSubacRoomsError.notFound,
    );
    expect(await errorFor(http.Response('', 409)), GroupSubacRoomsError.full);
    expect(await errorFor(http.Response('', 500)), GroupSubacRoomsError.server);
    expect(
      await errorFor(http.Response('{"code": 1}', 200)),
      GroupSubacRoomsError.server,
      reason: 'a malformed ticket',
    );
  });

  test('no connection is offline', () async {
    final client = GroupSubacRoomsClient(
      client: MockClient((_) => throw http.ClientException('no route')),
      baseUrl: 'https://example.org/subac',
    );
    await expectLater(
      client.create('Axmed'),
      throwsA(
        isA<GroupSubacRoomsException>().having(
          (e) => e.error,
          'error',
          GroupSubacRoomsError.offline,
        ),
      ),
    );
  });
}
