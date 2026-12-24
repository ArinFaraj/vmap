@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/platform/io.dart';

/// A server that takes connections and never says a word, as a captive
/// portal or a stalled proxy does. To a TLS client it is a hung handshake.
Future<ServerSocket> _silent({void Function()? onConnect}) async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final open = <Socket>[];
  server.listen((socket) {
    onConnect?.call();
    open.add(socket);
    socket.listen((_) {}, onError: (_) {});
  });
  addTearDown(() {
    for (final socket in open) {
      socket.destroy();
    }
    return server.close();
  });
  return server;
}

/// Sends every request through the proxy at [port].
class _Proxied extends HttpOverrides {
  _Proxied(this.port);

  final int port;

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) =>
      'PROXY 127.0.0.1:$port';
}

void main() {
  setUp(() => HttpOverrides.global = null);

  const short = Duration(milliseconds: 300);
  const guard = Duration(seconds: 4);

  Net client({int? perHost}) {
    final net = Net(perHost: perHost);
    addTearDown(net.close);
    return net;
  }

  /// What [request] fails with, or what it was still doing after [guard].
  Future<Object?> failure(Future<Object?> request) async {
    try {
      await request.timeout(guard, onTimeout: () => fail('still waiting'));
    } on TestFailure {
      rethrow;
    } catch (e) {
      return e;
    }
    return null;
  }

  test('a proxy that takes the request and stays silent times out', () async {
    final proxy = await _silent();
    HttpOverrides.global = _Proxied(proxy.port);
    addTearDown(() => HttpOverrides.global = null);
    final error = await failure(
      client().get('https://example.org/', const {}, timeout: short),
    );
    expect(error, isA<TimeoutException>());
  });

  test('a server that never answers the handshake times out', () async {
    final server = await _silent();
    final error = await failure(
      client().get(
        'https://127.0.0.1:${server.port}/',
        const {},
        timeout: short,
      ),
    );
    expect(error, isA<TimeoutException>());
  });

  test('a request still connecting is called off at once', () async {
    final server = await _silent();
    final cancel = Cancel();
    final request = failure(
      client().get(
        'https://127.0.0.1:${server.port}/',
        const {},
        cancel: cancel,
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    cancel.cancel();
    expect(await request, isA<Cancelled>());
  });

  test('a closed client lets go of a request still connecting', () async {
    final server = await _silent();
    final net = Net();
    final request = failure(
      net.get('https://127.0.0.1:${server.port}/', const {}),
    );
    await Future<void>.delayed(const Duration(milliseconds: 50));
    net.close();
    expect(await request, isNotNull);
  });

  test('requests that hung leave their places to the next ones', () async {
    var connections = 0;
    final server = await _silent(onConnect: () => connections++);
    final net = client(perHost: 2);
    Future<Object?> ask() => failure(
      net.get('https://127.0.0.1:${server.port}/', const {}, timeout: short),
    );
    await Future.wait([ask(), ask()]);
    expect(connections, 2);
    await ask();
    expect(connections, 3);
  });

  test('a host gets no more connections than asked for, all reused', () async {
    final ports = <int>{};
    var now = 0, most = 0;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      ports.add(request.connectionInfo!.remotePort);
      now++;
      if (now > most) most = now;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      now--;
      request.response.write('tile');
      await request.response.close();
    });
    final net = client(perHost: 4);
    final replies = await Future.wait([
      for (var i = 0; i < 40; i++)
        net.get('http://127.0.0.1:${server.port}/$i', const {}),
    ]);
    expect(replies.map((r) => r.status), everyElement(200));
    expect(most, 4);
    expect(ports, hasLength(4));
  });

  test('waiting for a place in the queue is not a timeout', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      request.response.write('tile');
      await request.response.close();
    });
    final net = client(perHost: 1);
    final replies = await Future.wait([
      for (var i = 0; i < 5; i++)
        net.get(
          'http://127.0.0.1:${server.port}/$i',
          const {},
          timeout: const Duration(milliseconds: 500),
        ),
    ]);
    expect(replies, hasLength(5));
  });
}
