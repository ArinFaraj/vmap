import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

/// A glTF file as it is drawn: every part of it stands where its nodes put
/// it, and the parts of one material are one mesh.
class Model {
  Model(this.meshes, this.images, this.middle, this.radius);

  final List<ModelMesh> meshes;

  /// The files of the pictures the materials name.
  final List<Uint8List> images;

  /// The ball round it, in its own space.
  final Vector3 middle;
  final double radius;
}

class ModelMesh {
  ModelMesh(this.vertices, this.indices, this.material);

  /// Twelve numbers a corner: position, normal, texture place, linear colour.
  final Float32List vertices;
  static const floats = 12;

  /// A [Uint16List] where the corners allow it, else a [Uint32List].
  final TypedData indices;
  int get indexCount => indices.lengthInBytes ~/ indices.elementSizeInBytes;

  final ModelMaterial material;
}

class ModelMaterial {
  ModelMaterial({
    required this.base,
    required this.emissive,
    required this.metalness,
    required this.roughness,
    required this.occlusion,
    required this.cutoff,
    required this.blended,
    required this.bothSides,
    required this.unlit,
    this.baseMap,
    this.surfaceMap,
    this.emissiveMap,
  });

  /// Linear.
  final List<double> base, emissive;
  final double metalness, roughness, occlusion, cutoff;
  final bool blended, bothSides, unlit;
  final ModelTexture? baseMap, surfaceMap, emissiveMap;
}

/// A picture by its place in [Model.images], and whether it goes on past its
/// edges.
typedef ModelTexture = ({int image, bool repeatX, bool repeatY, bool smooth});

/// Reads a `.glb` or `.gltf` file. [resolve] fetches a file it names beside
/// itself.
Future<GltfFile> openGltf(
  Uint8List bytes,
  Future<Uint8List> Function(String uri) resolve,
) async {
  Map<String, Object?> json;
  Uint8List? chunk;
  if (bytes.length >= 12 &&
      ByteData.sublistView(bytes).getUint32(0, Endian.little) == 0x46546C67) {
    final data = ByteData.sublistView(bytes);
    final version = data.getUint32(4, Endian.little);
    if (version != 2) throw FormatException('glTF version $version, not 2');
    Uint8List? text;
    for (var at = 12; at + 8 <= bytes.length;) {
      final length = data.getUint32(at, Endian.little);
      final kind = data.getUint32(at + 4, Endian.little);
      if (at + 8 + length > bytes.length) {
        throw const FormatException('the file is cut short');
      }
      final part = Uint8List.sublistView(bytes, at + 8, at + 8 + length);
      if (kind == 0x4E4F534A) text ??= part;
      if (kind == 0x004E4942) chunk ??= part;
      at += 8 + length;
    }
    if (text == null) throw const FormatException('a glb file without JSON');
    json = _object(jsonDecode(utf8.decode(text)));
  } else {
    json = _object(jsonDecode(utf8.decode(bytes)));
  }
  for (final name in _list(json['extensionsRequired'])) {
    if (!_known.contains(name) && !'$name'.startsWith('KHR_materials_')) {
      throw FormatException('it needs $name, which is not read');
    }
  }
  Future<Uint8List> fetch(String uri) async {
    if (uri.startsWith('data:')) return UriData.parse(uri).contentAsBytes();
    return resolve(Uri.decodeFull(uri));
  }

  final buffers = await Future.wait([
    for (final buffer in _maps(json['buffers']))
      if (buffer['uri'] case final String uri)
        fetch(uri)
      else
        Future.value(
          chunk ?? (throw const FormatException('a buffer without its bytes')),
        ),
  ]);
  final images = await Future.wait([
    for (final image in _maps(json['images']))
      image['uri'] is String
          ? fetch(image['uri']! as String)
          : Future<Uint8List?>.value(),
  ]);
  return GltfFile._(json, buffers, images);
}

const _known = {
  'KHR_mesh_quantization',
  'KHR_texture_transform',
  'EXT_texture_webp',
};

Map<String, Object?> _object(Object? value) => value is Map<String, Object?>
    ? value
    : throw const FormatException('not a glTF file');
List<Object?> _list(Object? value) => value is List ? value : const [];
List<Map<String, Object?>> _maps(Object? value) => [
  for (final item in _list(value)) _object(item),
];
double _number(Object? value, double otherwise) =>
    value is num ? value.toDouble() : otherwise;
List<double> _numbers(Object? value, List<double> otherwise) =>
    value is List && value.length == otherwise.length
    ? [for (final part in value) (part as num).toDouble()]
    : otherwise;

/// A file with everything it names at hand, from which [build] makes the
/// model. It can be handed to another isolate.
class GltfFile {
  GltfFile._(this._json, this._buffers, this._images)
    : _nodes = _maps(_json['nodes']),
      _accessors = _maps(_json['accessors']),
      _views = _maps(_json['bufferViews']);

  final Map<String, Object?> _json;
  final List<Uint8List> _buffers;
  final List<Uint8List?> _images;
  final List<Map<String, Object?>> _nodes, _accessors, _views;

  static Model build(GltfFile file) => file._build();

  Model _build() {
    final worlds = _worlds();
    final parts = <int, _Part>{};
    final meshes = _maps(_json['meshes']);
    for (final MapEntry(key: n, value: world) in worlds.entries) {
      final node = _nodes[n];
      final mesh = node['mesh'];
      if (mesh is! int) continue;
      final joints = switch (node['skin']) {
        final int skin => _joints(skin, worlds),
        _ => null,
      };
      for (final primitive in _maps(meshes[mesh]['primitives'])) {
        final material = switch (primitive['material']) {
          final int m => m,
          _ => -1,
        };
        _add(primitive, world, joints, parts[material] ??= _Part(), material);
      }
    }
    final used = <int, int>{};
    final images = <Uint8List>[];
    int? imageOf(int image) => used[image] ??= () {
      images.add(_image(image));
      return images.length - 1;
    }();
    final low = Vector3.all(double.infinity), high = -low;
    final made = <ModelMesh>[];
    for (final MapEntry(key: m, value: part) in parts.entries) {
      if (part.indexCount == 0) continue;
      final vertices = part.vertices;
      for (var i = 0; i < vertices.length; i += ModelMesh.floats) {
        final p = Vector3(vertices[i], vertices[i + 1], vertices[i + 2]);
        Vector3.min(low, p, low);
        Vector3.max(high, p, high);
      }
      made.add(
        ModelMesh(
          vertices,
          part.corners <= 0xFFFF
              ? Uint16List.fromList(part.indices)
              : Uint32List.fromList(part.indices),
          _material(m, imageOf),
        ),
      );
    }
    if (made.isEmpty) throw const FormatException('there is no mesh in it');
    made.sort(
      (a, b) =>
          (a.material.blended ? 1 : 0).compareTo(b.material.blended ? 1 : 0),
    );
    final middle = (low + high) * 0.5;
    var radius = 0.0;
    for (final mesh in made) {
      final v = mesh.vertices;
      for (var i = 0; i < v.length; i += ModelMesh.floats) {
        final x = v[i] - middle.x, y = v[i + 1] - middle.y;
        final z = v[i + 2] - middle.z;
        radius = math.max(radius, x * x + y * y + z * z);
      }
    }
    return Model(made, images, middle, math.sqrt(radius));
  }

  /// Where each node of the scene stands.
  Map<int, Matrix4> _worlds() {
    final worlds = <int, Matrix4>{};
    void visit(int n, Matrix4 parent) {
      if (worlds.containsKey(n)) {
        throw const FormatException('a node has two parents');
      }
      final world = worlds[n] = parent * _local(_nodes[n]) as Matrix4;
      for (final child in _list(_nodes[n]['children'])) {
        visit(child! as int, world);
      }
    }

    final scenes = _maps(_json['scenes']);
    final Iterable<int> roots;
    if (scenes.isEmpty) {
      final children = {
        for (final node in _nodes) ..._list(node['children']).cast<int>(),
      };
      roots = [
        for (var n = 0; n < _nodes.length; n++)
          if (!children.contains(n)) n,
      ];
    } else {
      final scene = _json['scene'];
      roots = _list(scenes[scene is int ? scene : 0]['nodes']).cast<int>();
    }
    for (final root in roots) {
      visit(root, Matrix4.identity());
    }
    return worlds;
  }

  static Matrix4 _local(Map<String, Object?> node) {
    if (node['matrix'] case final List<Object?> m) {
      return Matrix4.fromList([for (final v in m) (v! as num).toDouble()]);
    }
    final t = _numbers(node['translation'], const [0, 0, 0]);
    final r = _numbers(node['rotation'], const [0, 0, 0, 1]);
    final s = _numbers(node['scale'], const [1, 1, 1]);
    return Matrix4.compose(
      Vector3(t[0], t[1], t[2]),
      Quaternion(r[0], r[1], r[2], r[3]),
      Vector3(s[0], s[1], s[2]),
    );
  }

  /// The matrix of each joint of a skin, as the file's pose has it.
  List<Matrix4> _joints(int skin, Map<int, Matrix4> worlds) {
    final json = _maps(_json['skins'])[skin];
    final joints = _list(json['joints']).cast<int>();
    final inverse = switch (json['inverseBindMatrices']) {
      final int a => _read(a, 16),
      _ => null,
    };
    return [
      for (var j = 0; j < joints.length; j++)
        inverse == null
            ? worlds[joints[j]]!
            : worlds[joints[j]]! *
                      Matrix4.fromList(inverse.sublist(j * 16, j * 16 + 16))
                  as Matrix4,
    ];
  }

  void _add(
    Map<String, Object?> primitive,
    Matrix4 world,
    List<Matrix4>? joints,
    _Part part,
    int material,
  ) {
    final mode = primitive['mode'] ?? 4;
    if (mode is! int || mode < 4) return;
    final attributes = _object(primitive['attributes']);
    int? named(String name) => attributes[name] as int?;
    final at = named('POSITION');
    if (at == null) return;
    final positions = _read(at, 3);
    final count = positions.length ~/ 3;
    final normals = switch (named('NORMAL')) {
      final int a => _read(a, 3),
      _ => null,
    };
    final (set, turn) = _placing(material);
    final uvs = switch (named('TEXCOORD_$set')) {
      final int a => _read(a, 2),
      _ => null,
    };
    final colors = switch (named('COLOR_0')) {
      final int a => _read(a, _width(a)),
      _ => null,
    };
    final colorWidth = colors == null ? 0 : colors.length ~/ count;
    final bones = joints == null ? null : named('JOINTS_0');
    final boneOf = bones == null ? null : _read(bones, 4);
    final weightOf = bones == null ? null : _read(named('WEIGHTS_0')!, 4);

    final triangles = _triangles(primitive, mode, count);
    final placed = Float64List(count * 3);
    final turned = Float64List(count * 3);
    final p = Vector3.zero(), n = Vector3.zero();
    final still = _normalMatrix(world);
    for (var i = 0; i < count; i++) {
      var stand = world;
      var lean = still;
      if (joints != null && boneOf != null) {
        stand = Matrix4.zero();
        for (var k = 0; k < 4; k++) {
          final weight = weightOf![i * 4 + k];
          if (weight == 0) continue;
          final joint = joints[boneOf[i * 4 + k].toInt()].storage;
          for (var e = 0; e < 16; e++) {
            stand.storage[e] += joint[e] * weight;
          }
        }
        lean = _normalMatrix(stand);
      }
      p.setValues(positions[i * 3], positions[i * 3 + 1], positions[i * 3 + 2]);
      stand.transform3(p);
      p.copyIntoArray(placed, i * 3);
      if (normals == null) continue;
      n.setValues(normals[i * 3], normals[i * 3 + 1], normals[i * 3 + 2]);
      lean.transform(n);
      n.normalize();
      n.copyIntoArray(turned, i * 3);
    }
    if (joints == null && world.determinant() < 0) {
      for (var t = 0; t + 2 < triangles.length; t += 3) {
        final swap = triangles[t + 1];
        triangles[t + 1] = triangles[t + 2];
        triangles[t + 2] = swap;
      }
    }

    final first = part.corners;
    void corner(int i, double nx, double ny, double nz) {
      final u = uvs == null ? 0.0 : uvs[i * 2];
      final v = uvs == null ? 0.0 : uvs[i * 2 + 1];
      final at = part.corner();
      part._vertices
        ..[at] = placed[i * 3]
        ..[at + 1] = placed[i * 3 + 1]
        ..[at + 2] = placed[i * 3 + 2]
        ..[at + 3] = nx
        ..[at + 4] = ny
        ..[at + 5] = nz
        ..[at + 6] = turn[0] * u + turn[1] * v + turn[2]
        ..[at + 7] = turn[3] * u + turn[4] * v + turn[5];
      for (var c = 0; c < 4; c++) {
        part._vertices[at + 8 + c] = c < colorWidth
            ? colors![i * colorWidth + c]
            : 1;
      }
    }

    if (normals != null) {
      for (var i = 0; i < count; i++) {
        corner(i, turned[i * 3], turned[i * 3 + 1], turned[i * 3 + 2]);
      }
      for (final i in triangles) {
        part.index(first + i);
      }
      return;
    }
    // Without normals each triangle is flat, with corners of its own.
    Vector3 place(int i) =>
        Vector3(placed[i * 3], placed[i * 3 + 1], placed[i * 3 + 2]);
    for (var t = 0; t + 2 < triangles.length; t += 3) {
      final a = place(triangles[t]);
      final flat = (place(triangles[t + 1]) - a).cross(
        place(triangles[t + 2]) - a,
      );
      if (flat.normalize() == 0) continue;
      for (var k = 0; k < 3; k++) {
        part.index(part.corners);
        corner(triangles[t + k], flat.x, flat.y, flat.z);
      }
    }
  }

  static Matrix3 _normalMatrix(Matrix4 world) {
    final turn = world.getRotation();
    if (turn.determinant().abs() < 1e-30) return turn;
    return turn
      ..invert()
      ..transpose();
  }

  List<int> _triangles(Map<String, Object?> primitive, int mode, int count) {
    final order = switch (primitive['indices']) {
      final int a => [for (final v in _read(a, 1)) v.toInt()],
      _ => List.generate(count, (i) => i),
    };
    for (final i in order) {
      if (i >= count) throw const FormatException('an index past its corners');
    }
    if (mode == 4) return order..length -= order.length % 3;
    return [
      for (var i = 2; i < order.length; i++) ...[
        if (mode == 6) order[0] else order[i - (i.isEven ? 2 : 1)],
        if (mode == 6) order[i - 1] else order[i - (i.isEven ? 1 : 2)],
        order[i],
      ],
    ];
  }

  int _width(int accessor) => switch (_accessors[accessor]['type']) {
    'SCALAR' => 1,
    'VEC2' => 2,
    'VEC3' => 3,
    'VEC4' => 4,
    'MAT4' => 16,
    final type => throw FormatException('an accessor of $type'),
  };

  /// The numbers of [accessor], [width] an element.
  Float64List _read(int accessor, int width) {
    final json = _accessors[accessor];
    if (_width(accessor) != width) {
      throw FormatException('accessor $accessor is a ${json['type']}');
    }
    final count = json['count']! as int;
    final out = Float64List(count * width);
    final kind = json['componentType']! as int;
    final normalized = json['normalized'] == true;
    if (json['bufferView'] case final int view) {
      _numbersOf(
        view,
        json['byteOffset'] as int? ?? 0,
        kind,
        width,
        count,
        normalized,
        (i, k, value) => out[i * width + k] = value,
      );
    }
    if (json['sparse'] case final Map<String, Object?> sparse) {
      final some = sparse['count']! as int;
      final at = List.filled(some, 0);
      final places = _object(sparse['indices']);
      final values = _object(sparse['values']);
      _numbersOf(
        places['bufferView']! as int,
        places['byteOffset'] as int? ?? 0,
        places['componentType']! as int,
        1,
        some,
        false,
        (i, k, value) => at[i] = value.toInt(),
      );
      _numbersOf(
        values['bufferView']! as int,
        values['byteOffset'] as int? ?? 0,
        kind,
        width,
        some,
        normalized,
        (i, k, value) => out[at[i] * width + k] = value,
      );
    }
    return out;
  }

  void _numbersOf(
    int view,
    int offset,
    int kind,
    int width,
    int count,
    bool normalized,
    void Function(int element, int part, double value) take,
  ) {
    final bytes = ByteData.sublistView(_view(view));
    final size = switch (kind) {
      5120 || 5121 => 1,
      5122 || 5123 => 2,
      5125 || 5126 => 4,
      _ => throw FormatException('numbers of type $kind'),
    };
    final stride = _views[view]['byteStride'] as int? ?? size * width;
    if (count > 0 &&
        offset + (count - 1) * stride + size * width > bytes.lengthInBytes) {
      throw const FormatException('an accessor past the end of its bytes');
    }
    for (var i = 0; i < count; i++) {
      for (var k = 0; k < width; k++) {
        final at = offset + i * stride + k * size;
        final (double value, double most) = switch (kind) {
          5120 => (bytes.getInt8(at).toDouble(), 127),
          5121 => (bytes.getUint8(at).toDouble(), 255),
          5122 => (bytes.getInt16(at, Endian.little).toDouble(), 32767),
          5123 => (bytes.getUint16(at, Endian.little).toDouble(), 65535),
          5125 => (bytes.getUint32(at, Endian.little).toDouble(), 4294967295),
          _ => (bytes.getFloat32(at, Endian.little), 1),
        };
        take(i, k, normalized ? math.max(value / most, -1) : value);
      }
    }
  }

  Uint8List _view(int view) {
    final json = _views[view];
    final buffer = _buffers[json['buffer']! as int];
    final from = json['byteOffset'] as int? ?? 0;
    final length = json['byteLength']! as int;
    if (from + length > buffer.length) {
      throw const FormatException('a view past the end of its buffer');
    }
    return Uint8List.sublistView(buffer, from, from + length);
  }

  Uint8List _image(int image) =>
      _images[image] ??
      Uint8List.fromList(
        _view(_maps(_json['images'])[image]['bufferView']! as int),
      );

  Map<String, Object?> _materialOf(int m) =>
      m < 0 ? const {} : _maps(_json['materials'])[m];

  static Map<String, Object?> _under(Map<String, Object?> json, String name) =>
      switch (json[name]) {
        final Map<String, Object?> value => value,
        _ => const {},
      };

  /// Which texture places material [m] uses and how they are moved, by its
  /// first texture: a corner holds one place.
  (int, List<double>) _placing(int m) {
    final json = _materialOf(m);
    final surface = _under(json, 'pbrMetallicRoughness');
    for (final texture in [
      surface['baseColorTexture'],
      surface['metallicRoughnessTexture'],
      json['emissiveTexture'],
    ]) {
      if (texture is! Map<String, Object?>) continue;
      final move = _under(
        _under(texture, 'extensions'),
        'KHR_texture_transform',
      );
      final set = move['texCoord'] ?? texture['texCoord'] ?? 0;
      final by = _numbers(move['offset'], const [0, 0]);
      final scale = _numbers(move['scale'], const [1, 1]);
      final angle = _number(move['rotation'], 0);
      final c = math.cos(angle), s = math.sin(angle);
      return (
        set as int,
        [
          c * scale[0], s * scale[1], by[0], //
          -s * scale[0], c * scale[1], by[1],
        ],
      );
    }
    return (0, const [1, 0, 0, 0, 1, 0]);
  }

  ModelMaterial _material(int m, int? Function(int image) imageOf) {
    final json = _materialOf(m);
    final surface = _under(json, 'pbrMetallicRoughness');
    final more = _under(json, 'extensions');
    final surfaceTexture = _under(surface, 'metallicRoughnessTexture');
    final occlusion = _under(json, 'occlusionTexture');
    final strength = _number(
      _under(more, 'KHR_materials_emissive_strength')['emissiveStrength'],
      1,
    );
    final mode = json['alphaMode'];
    ModelTexture? texture(Object? json) =>
        json is Map<String, Object?> ? _texture(json, imageOf) : null;
    return ModelMaterial(
      base: _numbers(surface['baseColorFactor'], const [1, 1, 1, 1]),
      emissive: [
        for (final part in _numbers(json['emissiveFactor'], const [0, 0, 0]))
          part * strength,
      ],
      metalness: _number(surface['metallicFactor'], 1),
      roughness: _number(surface['roughnessFactor'], 1),
      occlusion:
          occlusion['index'] != null &&
              occlusion['index'] == surfaceTexture['index']
          ? _number(occlusion['strength'], 1)
          : 0,
      cutoff: mode == 'MASK' ? _number(json['alphaCutoff'], 0.5) : -1,
      blended: mode == 'BLEND',
      bothSides: json['doubleSided'] == true,
      unlit: more.containsKey('KHR_materials_unlit'),
      baseMap: texture(surface['baseColorTexture']),
      surfaceMap: texture(surface['metallicRoughnessTexture']),
      emissiveMap: texture(json['emissiveTexture']),
    );
  }

  ModelTexture? _texture(
    Map<String, Object?> json,
    int? Function(int image) imageOf,
  ) {
    final texture = _maps(_json['textures'])[json['index']! as int];
    final webp = _under(_under(texture, 'extensions'), 'EXT_texture_webp');
    final source = texture['source'] ?? webp['source'];
    if (source is! int) return null;
    final sampler = switch (texture['sampler']) {
      final int s => _maps(_json['samplers'])[s],
      _ => const <String, Object?>{},
    };
    return (
      image: imageOf(source)!,
      repeatX: sampler['wrapS'] != 33071,
      repeatY: sampler['wrapT'] != 33071,
      smooth: sampler['magFilter'] != 9728,
    );
  }
}

/// The corners and triangles of one material as they gather.
class _Part {
  Float32List _vertices = Float32List(1024 * ModelMesh.floats);
  Uint32List _indices = Uint32List(4096);
  int corners = 0, indexCount = 0;

  Float32List get vertices => _vertices.sublist(0, corners * ModelMesh.floats);
  Uint32List get indices => Uint32List.sublistView(_indices, 0, indexCount);

  /// Room for one more corner, and where it begins.
  int corner() {
    final at = corners++ * ModelMesh.floats;
    if (at == _vertices.length) {
      _vertices = Float32List(at * 2)..setRange(0, at, _vertices);
    }
    return at;
  }

  void index(int corner) {
    if (indexCount == _indices.length) {
      _indices = Uint32List(indexCount * 2)..setRange(0, indexCount, _indices);
    }
    _indices[indexCount++] = corner;
  }
}
