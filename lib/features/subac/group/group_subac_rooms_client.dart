import 'dart:convert';

import 'package:http/http.dart' as http;

import 'group_subac_state.dart';

/// Why creating or joining a group Subac failed, for the message the
/// person sees.
enum GroupSubacRoomsError {
  /// No session has that code (or it has ended).
  notFound,

  /// The session already has its ten people.
  full,

  /// The server could not be reached.
  offline,

  /// The server answered with something unexpected.
  server,
}

class GroupSubacRoomsException implements Exception {
  final GroupSubacRoomsError error;

  const GroupSubacRoomsException(this.error);

  @override
  String toString() => 'GroupSubacRoomsException(${error.name})';
}

/// What it takes to enter a group Subac's LiveKit room: where it is, the
/// token the server minted for this person, and the session's code to share.
typedef GroupSubacTicket = ({String code, String url, String token});

/// Talks to the server's Subac rooms service, which hands out session codes
/// and LiveKit tokens (the LiveKit secret never leaves the server):
///
/// ```
/// POST <base>/rooms                {"name": "Axmed", "max_members": 5}
///   201 → {"code": "K7M2QX", "url": "wss://…", "token": "…"}
/// POST <base>/rooms/<code>/join    {"name": "Cali"}
///   200 → {"code": "K7M2QX", "url": "wss://…", "token": "…"}
///   404 no such session · 409 full
/// ```
///
/// Point it elsewhere at build time with
/// `--dart-define=SUBAC_ROOMS_URL=http://127.0.0.1:8090/subac`. A base URL
/// may carry a path prefix; endpoints are resolved underneath it.
class GroupSubacRoomsClient {
  static const String defaultBaseUrl = String.fromEnvironment(
    'SUBAC_ROOMS_URL',
    defaultValue: 'https://212.47.78.160/subac',
  );

  /// Most people in one session: everyone's voice goes to everyone.
  static const int maxMembers = GroupSubacState.maxCapacity;

  static const Duration _timeout = Duration(seconds: 15);

  final http.Client _http;
  final Uri baseUrl;

  GroupSubacRoomsClient({http.Client? client, String? baseUrl})
    : _http = client ?? http.Client(),
      baseUrl = Uri.parse(baseUrl ?? defaultBaseUrl);

  /// Opens a new session with [name] as its host, for at most [maxMembers]
  /// people (the server's most when null).
  Future<GroupSubacTicket> create(String name, {int? maxMembers}) =>
      _post('rooms', {'name': name, 'max_members': ?maxMembers});

  /// Joins the session [code] as [name].
  Future<GroupSubacTicket> join(String code, String name) => _post(
    'rooms/${Uri.encodeComponent(normalizeCode(code))}/join',
    {'name': name},
  );

  /// Opens the connection to the server ahead of [create] or [join], so the
  /// secure handshake — several round trips on a slow line — is done while
  /// the person is still choosing. Kept open a short while by [_http]; any
  /// failure is left for the real request to report.
  Future<void> warmUp() async {
    try {
      await _http.get(_endpoint('healthz')).timeout(_timeout);
    } on Exception {
      // Nothing to report yet.
    }
  }

  /// Codes are shown in capitals without gaps; people type them however.
  static String normalizeCode(String code) =>
      code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  Future<GroupSubacTicket> _post(String path, Map<String, Object?> body) async {
    final http.Response response;
    try {
      response = await _http
          .post(
            _endpoint(path),
            headers: const {'content-type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(_timeout);
    } on Exception {
      throw const GroupSubacRoomsException(GroupSubacRoomsError.offline);
    }
    switch (response.statusCode) {
      case 200 || 201:
        try {
          final json = (jsonDecode(response.body) as Map)
              .cast<String, Object?>();
          return (
            code: json['code']! as String,
            url: json['url']! as String,
            token: json['token']! as String,
          );
        } on Object {
          throw const GroupSubacRoomsException(GroupSubacRoomsError.server);
        }
      case 404:
        throw const GroupSubacRoomsException(GroupSubacRoomsError.notFound);
      case 409:
        throw const GroupSubacRoomsException(GroupSubacRoomsError.full);
      default:
        throw const GroupSubacRoomsException(GroupSubacRoomsError.server);
    }
  }

  Uri _endpoint(String path) {
    final basePath = baseUrl.path;
    final prefix = basePath.endsWith('/')
        ? basePath.substring(0, basePath.length - 1)
        : basePath;
    return baseUrl.replace(path: '$prefix/$path');
  }

  void close() => _http.close();
}
