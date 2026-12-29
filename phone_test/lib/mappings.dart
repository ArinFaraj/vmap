/// What `/proc/self/smaps` tells of the memory drivers mapped into the app.
class Mappings {
  Mappings.of(Iterable<String> smaps) {
    final head = RegExp(r'^([0-9a-f]+)-([0-9a-f]+) (\S+) \S+ \S+ \d+ *(.*)$');
    _Group? group;
    for (final line in smaps) {
      if (line.startsWith('Rss:')) {
        group?.rss += int.parse(RegExp(r'\d+').firstMatch(line)![0]!);
        continue;
      }
      final match = head.firstMatch(line);
      if (match == null) continue;
      final name = match[4]!;
      group = match[3] != '---p' && _isMemory(name)
          ? _byName.putIfAbsent(_kindOf(name), _Group.new)
          : null;
      group?.add(
        (int.parse(match[2]!, radix: 16) - int.parse(match[1]!, radix: 16)) >>
            10,
      );
    }
  }

  final Map<String, _Group> _byName = {};

  /// Why the list could not be read, or null.
  String? fault;

  /// Whether [name] is not a file the app only reads. Room only set aside,
  /// which nothing may touch, is left out before.
  static bool _isMemory(String name) =>
      !name.startsWith('/') && name != '[vsyscall]' ||
      _isDriver(name) ||
      _isShared(name) ||
      name.startsWith('/dev/') && !name.contains('__properties__');

  /// Not the driver's library, whose name can hold the same word.
  static bool _isDriver(String name) =>
      name.toLowerCase().contains('mali') && !name.contains('.so');

  static bool _isShared(String name) {
    final small = name.toLowerCase();
    return !small.contains('.so') &&
        (small.contains('dmabuf') || small.contains('gralloc'));
  }

  /// [name] without what differs from one mapping to the next.
  static String _kindOf(String name) =>
      name.replaceAll(RegExp(r'\b(0x)?[0-9a-f]{5,}\b|\b\d{2,}\b'), 'N');

  /// The driver's own mappings and the images it shares, in one line.
  String summary() {
    if (fault case final fault?) return 'mappings not read: $fault';
    String told(String what, bool Function(String) belongs) {
      final all = _Group();
      _byName.forEach((name, group) {
        if (belongs(name)) all.take(group);
      });
      return '$what $all';
    }

    return [
      told('mali', _isDriver),
      told('dmabuf and gralloc', (n) => _isShared(n) && !_isDriver(n)),
    ].join('; ');
  }

  /// The ten kinds of mappings that take the most room, files left out, for a
  /// driver that names its own in another way.
  List<String> largest() {
    final all = _byName.entries.toList()
      ..sort((a, b) => b.value.size.compareTo(a.value.size));
    return [
      for (final MapEntry(:key, :value) in all.take(10))
        '${key.isEmpty ? 'no name' : key}: $value',
    ];
  }
}

/// Mappings taken together, their sizes in kilobytes.
class _Group {
  int size = 0, rss = 0, count = 0;
  final Map<int, int> sizes = {};

  void add(int kilobytes) {
    size += kilobytes;
    count++;
    sizes[kilobytes] = (sizes[kilobytes] ?? 0) + 1;
  }

  void take(_Group other) {
    size += other.size;
    rss += other.rss;
    count += other.count;
    other.sizes.forEach((k, n) => sizes[k] = (sizes[k] ?? 0) + n);
  }

  @override
  String toString() {
    if (count == 0) return 'none';
    final common = sizes.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : b.key.compareTo(a.key);
      });
    return '${size >> 10} MB in $count, ${rss >> 10} MB of it resident ('
        '${common.take(5).map((e) => '${e.value} x ${e.key} KB').join(', ')})';
  }
}
