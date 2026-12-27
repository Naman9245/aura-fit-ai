import 'dart:convert';
import 'dart:io';

import 'package:aurafit/data/account.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Deleting an account over a network that can fail at any point: whatever
/// the app says of it has to be known, not guessed.
void main() {
  late _Server server;
  late SupabaseClient client;
  late SupabaseAccountService service;

  setUp(() async {
    server = await _Server.start();
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await client.auth.recoverSession(_session());
    service = SupabaseAccountService(
      connect: () async => client,
      answerWithin: const Duration(milliseconds: 400),
    );
  });
  tearDown(() async {
    await client.dispose();
    await server.close();
  });

  Future<AccountFailure?> delete() async {
    try {
      await service.deleteAccount();
      return null;
    } on AccountException catch (error) {
      return error.failure;
    }
  }

  test('a clear yes is a deletion', () async {
    expect(await delete(), isNull);
    expect(server.there, isFalse);
    expect(server.asked, 1);
  });

  test('with no connection it is never asked for', () async {
    server.onLook = [_Reply.dropped];
    expect(await delete(), AccountFailure.offline);
    expect(server.asked, 0);
    expect(server.there, isTrue);
  });

  test('an answer lost after it was deleted is found out', () async {
    server.onDelete = [_Reply.deletedThenDropped];
    expect(await delete(), isNull);
    expect(server.there, isFalse);
    expect(server.asked, 1);
  });

  test('an answer that takes too long is found out as well', () async {
    server.onDelete = [_Reply.deletedThenSilent];
    expect(await delete(), isNull);
    expect(server.there, isFalse);
  });

  test('with the network gone after asking, nobody claims to know', () async {
    server
      ..onDelete = [_Reply.deletedThenDropped]
      ..onLook = [_Reply.ok, _Reply.dropped];
    expect(await delete(), AccountFailure.unconfirmed);
    expect(await service.look(), AccountFound.gone);
  });

  test('a request that never arrived is sent once more', () async {
    server.onDelete = [_Reply.dropped];
    expect(await delete(), isNull);
    expect(server.asked, 2);
    expect(server.there, isFalse);
  });

  test('never arriving twice leaves it open', () async {
    server.onDelete = [_Reply.dropped, _Reply.dropped];
    expect(await delete(), AccountFailure.unconfirmed);
    expect(await service.look(), AccountFound.there);
  });

  test("the server's no means it's still there", () async {
    server.onDelete = [_Reply.refused];
    expect(await delete(), AccountFailure.failed);
    expect(server.there, isTrue);
    expect(server.asked, 1);
  });

  test("a no about an account that's already gone is a deletion", () async {
    // The function as it was before it knew of accounts already gone.
    server.onDelete = [_Reply.deletedThenRefused];
    expect(await delete(), isNull);
  });

  test('an account deleted before is not asked for again', () async {
    server.there = false;
    expect(await delete(), isNull);
    expect(server.asked, 0);
  });

  test('a session that ran out proves nothing', () async {
    server.onLook = [_Reply.badSession];
    expect(await service.look(), AccountFound.unknown);
  });
}

enum _Reply {
  ok,
  dropped,
  deletedThenDropped,
  deletedThenSilent,
  deletedThenRefused,
  refused,
  badSession,
}

String _session() {
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final expires =
      DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
      1000;
  return jsonEncode({
    'access_token':
        '${part({'alg': 'HS256', 'typ': 'JWT'})}.'
        '${part({'sub': 'account-1', 'exp': expires})}.c2ln',
    'refresh_token': 'refresh',
    'token_type': 'bearer',
    'expires_in': 3600,
    'user': _user,
  });
}

const _user = {
  'id': 'account-1',
  'aud': 'authenticated',
  'email': 'me@example.com',
  'app_metadata': <String, Object?>{},
  'user_metadata': <String, Object?>{},
  'created_at': '2026-11-22T04:00:00Z',
};

/// Auth and the delete-account function, for one account. Each request takes
/// the next of its replies; after them, everything works.
class _Server {
  _Server._(this._http) {
    _http.listen(_answer);
  }

  static Future<_Server> start() async =>
      _Server._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _http;
  int get port => _http.port;

  var there = true;
  var asked = 0;
  var onDelete = <_Reply>[];
  var onLook = <_Reply>[];

  Future<void> close() => _http.close(force: true);

  Future<void> _answer(HttpRequest request) async {
    await request.drain<void>();
    final deleting = request.uri.path == '/functions/v1/delete-account';
    if (deleting) asked++;
    final replies = deleting ? onDelete : onLook;
    final reply = replies.isEmpty ? _Reply.ok : replies.removeAt(0);
    switch (reply) {
      case _Reply.dropped:
        return _drop(request);
      case _Reply.deletedThenDropped:
        there = false;
        return _drop(request);
      case _Reply.deletedThenSilent:
        there = false;
        return;
      case _Reply.deletedThenRefused:
        there = false;
        return _say(request, 502, {'error': 'not_deleted'});
      case _Reply.refused:
        return _say(request, 502, {'error': 'not_deleted'});
      case _Reply.badSession:
        return _say(request, 403, {
          'code': 'bad_jwt',
          'message': 'token is expired',
        });
      case _Reply.ok when deleting:
        there = false;
        return _say(request, 200, {'deleted': true});
      case _Reply.ok:
        return there
            ? _say(request, 200, _user)
            : _say(request, 403, {
                'code': 'user_not_found',
                'message': 'User from sub claim in JWT does not exist',
              });
    }
  }

  Future<void> _drop(HttpRequest request) async =>
      (await request.response.detachSocket(writeHeaders: false)).destroy();

  Future<void> _say(HttpRequest request, int status, Object body) {
    request.response
      ..statusCode = status
      ..headers.contentType = ContentType.json
      ..headers.set('x-supabase-api-version', '2024-01-01')
      ..write(jsonEncode(body));
    return request.response.close();
  }
}
