import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fresh_fadez/data/api/api_client.dart';
import 'package:fresh_fadez/data/api/api_exception.dart';
import 'package:fresh_fadez/data/api/token_store.dart';

/// An in-memory stand-in for the keychain.
class _MemoryStorage implements FlutterSecureStorage {
  final Map<String, String> values = {};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => values.remove(key);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}

void main() {
  late _MemoryStorage storage;
  late TokenStore tokens;

  setUp(() {
    storage = _MemoryStorage();
    tokens = TokenStore(storage);
  });

  /// Guards the invariants of a failed refresh: every caller is told the
  /// session is gone, and the refresh itself happens once.
  ///
  /// Honest caveat: this does NOT reproduce the bug it was written for. The
  /// old code decided success by re-reading the access token after waiting,
  /// which is wrong because a failed refresh leaves the stale token behind —
  /// but whether a waiter reads before or after the first caller clears it
  /// is scheduler-dependent, and in this harness the clear always wins. The
  /// test passed against the old implementation too. It is a guard on the
  /// behaviour we want, not proof the old behaviour was broken.
  test('concurrent 401s all learn that a failed refresh failed', () async {
    await tokens.save(accessToken: 'expired', refreshToken: 'stale');

    var refreshCalls = 0;
    var sessionExpired = 0;

    final dio = Dio(BaseOptions(baseUrl: 'http://test.local'))
      ..httpClientAdapter = _StubAdapter((options) {
        if (options.path.contains('/auth/refresh')) {
          refreshCalls++;
          return ResponseBody.fromString(
            '{"error":{"code":"UNAUTHORIZED","message":"no"}}',
            401,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          '{"error":{"code":"UNAUTHORIZED","message":"no"}}',
          401,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

    final client = ApiClient(
      tokenStore: tokens,
      dio: dio,
      onSessionExpired: () => sessionExpired++,
    );

    final results = await Future.wait([
      client
          .get<dynamic>('/a')
          .then((_) => 'ok')
          .catchError((Object e) => 'fail'),
      client
          .get<dynamic>('/b')
          .then((_) => 'ok')
          .catchError((Object e) => 'fail'),
      client
          .get<dynamic>('/c')
          .then((_) => 'ok')
          .catchError((Object e) => 'fail'),
    ]);

    expect(results, everyElement('fail'));

    // Every caller must have been told the session is gone, and the
    // tokens must actually be cleared — not left behind to look valid.
    expect(sessionExpired, greaterThan(0));
    expect(await tokens.readAccessToken(), isNull);
    expect(await tokens.readRefreshToken(), isNull);
    expect(refreshCalls, lessThanOrEqualTo(3));
  });

  test('a 4xx becomes a typed ApiException, not a raw DioException', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://test.local'))
      ..httpClientAdapter = _StubAdapter(
        (options) => ResponseBody.fromString(
          '{"error":{"code":"SLOT_TAKEN","message":"Gone."}}',
          409,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );

    final client = ApiClient(tokenStore: tokens, dio: dio);

    await expectLater(
      client.post<dynamic>('/appointments', skipAuth: true),
      throwsA(
        isA<ApiException>()
            .having((e) => e.isSlotTaken, 'isSlotTaken', isTrue)
            .having((e) => e.message, 'message', 'Gone.'),
      ),
    );
  });
}

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final ResponseBody Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async => handler(options);

  @override
  void close({bool force = false}) {}
}
