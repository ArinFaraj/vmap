import 'dart:async';
import 'dart:convert';

import '../errors.dart';
import '../options.dart';
import '../platform.dart';
import '../net/net.dart';
import 'style.dart';

/// Loads [style] and hands [use] each document worth drawing, once [ready]
/// completes and until [cancel] calls it off: one given as JSON at once;
/// one named by address first from the copy [network] kept from the last
/// run, then as downloaded when that differs, which is kept for the next.
/// [onError] is told of every failure, and whether a document was drawn all
/// the same.
Future<void> loadStyle(
  VmapStyle style,
  VmapNetworkOptions network, {
  required Future<void> ready,
  required Cancel cancel,
  required FutureOr<void> Function(Map<String, Object?> document) use,
  required void Function(VmapError error, {required bool drawn}) onError,
}) async {
  final document = style.document;
  if (document != null) {
    await ready;
    if (cancel.cancelled) return;
    try {
      await use(document);
    } catch (e) {
      onError(VmapError(VmapErrorKind.style, e), drawn: false);
    }
    return;
  }
  final url = style.url!;
  final directory = network.cacheDirectory;
  final file = directory == null
      ? null
      : '$directory/style-${cacheKey(url)}.json';
  String? remembered;
  var drawn = false;
  try {
    if (file != null && fileExists(file)) {
      remembered = utf8.decode(await readFile(file));
      await ready;
      if (cancel.cancelled) return;
      await use(jsonDecode(remembered) as Map<String, Object?>);
      if (cancel.cancelled) return;
      drawn = true;
    }
  } catch (_) {
    remembered = null;
  }
  final client = Net(userAgent: network.userAgent, directory: directory);
  try {
    final reply = await client.get(
      url,
      network.headers,
      timeout: const Duration(seconds: 10),
      cancel: cancel,
    );
    final body = utf8.decode(reply.okBody(url));
    await ready;
    if (cancel.cancelled || body == remembered) return;
    await use(jsonDecode(body) as Map<String, Object?>);
    if (cancel.cancelled) return;
    drawn = true;
    if (file != null) await writeFile(file, reply.bytes);
  } catch (e) {
    if (!cancel.cancelled) {
      onError(
        VmapError(VmapErrorKind.style, e, url: url, willRetry: !drawn),
        drawn: drawn,
      );
    }
  } finally {
    client.close();
  }
}
