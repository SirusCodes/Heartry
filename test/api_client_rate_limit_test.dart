import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/services/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _InMemoryTokenStore implements TokenStore {
  final Map<String, String> _values = {};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

void main() {
  test('waits Retry-After duration on 429 and retries once successfully', () async {
    var now = DateTime.utc(2026, 12, 31, 0, 0, 0);
    final delays = <Duration>[];
    var calls = 0;

    final client = ApiClient(
      baseUrl: 'https://api.example.com',
      tokenStore: _InMemoryTokenStore(),
      clock: () => now,
      delay: (duration) async {
        delays.add(duration);
        now = now.add(duration);
      },
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({'error': 'RATE_LIMITED', 'message': 'Slow down', 'retryAfter': 15}),
            429,
            headers: {'retry-after': '12'},
          );
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    final response = await client.get(client.buildUri('/api/v1/sync/pull'), authenticated: false);

    expect(calls, 2);
    expect(response.statusCode, 200);
    expect(delays, [const Duration(seconds: 12)]);
  });

  test('falls back to JSON retryAfter field when Retry-After header is absent', () async {
    var now = DateTime.utc(2026, 12, 31, 0, 0, 0);
    final delays = <Duration>[];
    var calls = 0;

    final client = ApiClient(
      baseUrl: 'https://api.example.com',
      tokenStore: _InMemoryTokenStore(),
      clock: () => now,
      delay: (duration) async {
        delays.add(duration);
        now = now.add(duration);
      },
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({'error': 'RATE_LIMITED', 'message': 'Slow down', 'retryAfter': 7}),
            429,
          );
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    final response = await client.get(client.buildUri('/health'), authenticated: false);

    expect(calls, 2);
    expect(response.statusCode, 200);
    expect(delays, [const Duration(seconds: 7)]);
  });

  test('waits remaining cooldown before sending subsequent requests', () async {
    var now = DateTime.utc(2026, 12, 31, 0, 0, 0);
    final delays = <Duration>[];
    var calls = 0;

    final client = ApiClient(
      baseUrl: 'https://api.example.com',
      tokenStore: _InMemoryTokenStore(),
      maxRateLimitRetries: 0,
      clock: () => now,
      delay: (duration) async {
        delays.add(duration);
        now = now.add(duration);
      },
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({'error': 'RATE_LIMITED', 'message': 'Wait'}),
            429,
            headers: {'Retry-After': '10'},
          );
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    final first = await client.get(client.buildUri('/health'), authenticated: false);
    expect(first.statusCode, 429);
    expect(
      () => client.decodeJsonResponse(first),
      throwsA(
        isA<RateLimitException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 10)),
      ),
    );

    // 4 seconds pass; next request should wait the remaining 6 seconds.
    now = now.add(const Duration(seconds: 4));
    final second = await client.get(client.buildUri('/health'), authenticated: false);
    expect(second.statusCode, 200);
    expect(delays, [const Duration(seconds: 6)]);
  });

  test('does not auto-wait when Retry-After exceeds maxRateLimitWait', () async {
    var now = DateTime.utc(2026, 12, 31, 0, 0, 0);
    final delays = <Duration>[];
    var calls = 0;

    final client = ApiClient(
      baseUrl: 'https://api.example.com',
      tokenStore: _InMemoryTokenStore(),
      maxRateLimitWait: const Duration(seconds: 30),
      clock: () => now,
      delay: (duration) async {
        delays.add(duration);
        now = now.add(duration);
      },
      httpClient: MockClient((request) async {
        calls++;
        return http.Response(
          jsonEncode({'error': 'RATE_LIMITED', 'message': 'Too many requests'}),
          429,
          headers: {'Retry-After': '120'},
        );
      }),
    );

    final response = await client.get(client.buildUri('/health'), authenticated: false);
    expect(calls, 1);
    expect(delays, isEmpty);
    expect(
      () => client.decodeJsonResponse(response),
      throwsA(isA<RateLimitException>().having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 120))),
    );
  });

  test('staggers concurrent requests queued behind cooldown to avoid thundering herd', () async {
    var now = DateTime.utc(2026, 12, 31, 0, 0, 0);
    final start = now;
    final delays = <Duration>[];
    final waiters = <({Duration duration, Completer<void> completer})>[];
    var calls = 0;

    final client = ApiClient(
      baseUrl: 'https://api.example.com',
      tokenStore: _InMemoryTokenStore(),
      maxRateLimitRetries: 0,
      rateLimitReleaseSpacing: const Duration(milliseconds: 500),
      rateLimitMaxJitter: Duration.zero,
      clock: () => now,
      delay: (duration) {
        delays.add(duration);
        final completer = Completer<void>();
        waiters.add((duration: duration, completer: completer));
        return completer.future;
      },
      httpClient: MockClient((request) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({'error': 'RATE_LIMITED', 'message': 'Wait'}),
            429,
            headers: {'Retry-After': '10'},
          );
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      }),
    );

    // First call triggers 429 and sets cooldown to +10s (without consuming a retry slot).
    final first = await client.get(client.buildUri('/health'), authenticated: false);
    expect(first.statusCode, 429);

    // Three concurrent requests arrive while rate-limited and suspend on their own staggered timers.
    final pending = Future.wait([
      client.get(client.buildUri('/health'), authenticated: false),
      client.get(client.buildUri('/health'), authenticated: false),
      client.get(client.buildUri('/health'), authenticated: false),
    ]);

    await Future<void>.delayed(Duration.zero);
    expect(
      delays,
      const [
        Duration(milliseconds: 10000),
        Duration(milliseconds: 10500),
        Duration(milliseconds: 11000),
      ],
    );

    // Advance fake clock and release timers in scheduled order.
    for (final waiter in waiters) {
      now = start.add(waiter.duration);
      waiter.completer.complete();
    }

    final results = await pending;
    expect(results.every((r) => r.statusCode == 200), isTrue);
  });
}
