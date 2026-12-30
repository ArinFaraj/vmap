import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:vector_math/vector_math_64.dart';

import 'motion.dart';

/// A glTF file as it is drawn: every part of it stands where its nodes put
/// it, and the parts of one material are one mesh.
class Model {
  Model(
    this.meshes,
    this.pictures,
    this.middle,
    this.radius, {
    this.motion,
    this.leftOut = const [],
  });

  final List<ModelMesh> meshes;

  /// The files of the pictures the materials name.
  final List<ModelPicture> pictures;

  /// How it moves, where the file says so.
  final Motion? motion;

  /// What the file asks for and is not drawn.
  final List<String> leftOut;

  /// The ball round it in every pose, in its own space.
  final Vector3 middle;
  final double radius;
}

/// The file of a picture. The red of [shade] takes the place of its own; it
/// is white where [file] is null.
typedef ModelPicture = ({Uint8List? file, Uint8List? shade});

class ModelMesh {
  ModelMesh(this.vertices, this.indices, this.material, {this.moving = false});

  /// Twelve numbers a corner: position, normal, texture place, linear colour.
  /// Of a model that moves, four more: the bones the corner hangs on, each its
  /// number and, as the fraction, its share.
  final Float32List vertices;
  final bool moving;
  static const still = 12;
  int get floats => moving ? still + 4 : still;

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
    this.through = 0,
    this.bumps = 1,
    this.bumpPlace = const [1, 0, 0, 0, 1, 0],
    this.tinted = true,
    this.baseMap,
    this.surfaceMap,
    this.emissiveMap,
    this.normalMap,
  });

  /// Linear.
  final List<double> base, emissive;
  final double metalness, roughness, occlusion, cutoff;

  /// How much light goes through it, and how deep its normal map is.
  final double through, bumps;

  /// From a corner's texture place to that of the normal map.
  final List<double> bumpPlace;
  final bool blended, bothSides, unlit;

  /// Whether the tint of a place colours it.
  final bool tinted;
  final ModelTexture? baseMap, surfaceMap, emissiveMap, normalMap;
}

/// A picture by its place in [Model.pictures], and what is past its edges.
typedef ModelTexture = ({int image, Edge x, Edge y, bool smooth});

enum Edge {
  clamp,
  repeat,
  mirror;

  static Edge of(Object? wrap) => switch (wrap) {
    33071 => clamp,
    33648 => mirror,
    _ => repeat,
  };
}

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
      throw FormatException(
        'it needs $name, which is not read: save it without',
      );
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
  'KHR_node_visibility',
  'KHR_lights_punctual',
  'KHR_animation_pointer',
  'KHR_xmp_json_ld',
  'EXT_texture_webp',
  'EXT_mesh_gpu_instancing',
};

/// The extensions of a material that change how it is drawn here, or change
/// nothing without the light bent by glass.
const _drawn = {
  'KHR_materials_unlit',
  'KHR_materials_emissive_strength',
  'KHR_materials_pbrSpecularGlossiness',
  'KHR_materials_transmission',
  'KHR_materials_volume',
  'KHR_materials_ior',
  'KHR_materials_dispersion',
  'KHR_materials_variants',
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
    : [...otherwise];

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

  /// Makes the model, with the animations [clips] names, or with all of them
  /// where that is null. The materials [tinted] names take a place's tint, or
  /// all of them where that is null.
  static Model build(
    GltfFile file, {
    Set<String>? clips,
    Set<String>? tinted,
  }) => (file.._tint(tinted))._build(clips);

  Set<String>? _tinted;

  void _tint(Set<String>? names) {
    final has = {for (final json in _maps(_json['materials'])) json['name']};
    for (final name in names ?? const <String>{}) {
      if (has.contains(name)) continue;
      throw FormatException(
        'it has no material $name, only ${has.nonNulls.join(', ')}',
      );
    }
    _tinted = names;
  }

  final Set<String> _leftOut = {};
  final Set<int> _hidden = {};

  Model _build(Set<String>? wanted) {
    final worlds = _worlds(_nodes.map(_local).toList());
    final clips = _clips(wanted);
    final moved = _moved(clips);
    final bones = <_Bone, int>{};
    int boneOf(_Bone bone) => bones[bone] ??= bones.length + 1;
    final skins = [for (final skin in _maps(_json['skins'])) _skin(skin)];
    final parts = <int, _Part>{};
    final meshes = _maps(_json['meshes']);
    final moves = moved.isNotEmpty;
    for (final MapEntry(key: n, value: world) in worlds.entries) {
      final node = _nodes[n];
      final mesh = node['mesh'];
      if (mesh is! int || _hidden.contains(n)) continue;
      final skin = node['skin'] is int ? skins[node['skin']! as int] : null;
      final skinMoves = skin != null && skin.joints.any(moved.contains);
      final weights = _list(node['weights'] ?? meshes[mesh]['weights']);
      final each = skin == null ? _instances(node) : [Matrix4.identity()];
      for (final primitive in _maps(meshes[mesh]['primitives'])) {
        final material = switch (primitive['material']) {
          final int m => m,
          _ => -1,
        };
        final part = parts[material] ??= _Part(
          moves ? ModelMesh.still + 4 : ModelMesh.still,
        );
        for (final one in each) {
          final whole = world * one as Matrix4;
          _add(
            primitive,
            material,
            part,
            weights,
            place: skin != null || moved.contains(n) ? one : whole,
            mirrored: skin == null && whole.determinant() < 0,
            joints: skin == null || skinMoves
                ? null
                : [
                    for (final (j, joint) in skin.joints.indexed)
                      worlds[joint]! * skin.inverse[j] as Matrix4,
                  ],
            bones: skinMoves
                ? [
                    for (final (j, joint) in skin.joints.indexed)
                      boneOf((node: joint, inverse: skin.inverse[j])),
                  ]
                : skin == null && moved.contains(n)
                ? [boneOf((node: n, inverse: null))]
                : null,
          );
        }
      }
    }
    final pictures = <ModelPicture>[];
    final used = <(int?, int?), int>{};
    int pictureOf(int? image, int? shade) => used[(image, shade)] ??= () {
      pictures.add((
        file: image == null ? null : _image(image),
        shade: shade == null ? null : _image(shade),
      ));
      return pictures.length - 1;
    }();
    final made = <ModelMesh>[];
    for (final MapEntry(key: m, value: part) in parts.entries) {
      if (part.indexCount == 0) continue;
      made.add(
        ModelMesh(
          part.vertices,
          part.corners <= 0xFFFF
              ? Uint16List.fromList(part.indices)
              : Uint32List.fromList(part.indices),
          _material(m, pictureOf),
          moving: moves,
        ),
      );
    }
    if (made.isEmpty) throw const FormatException('there is no mesh in it');
    made.sort(
      (a, b) =>
          (a.material.blended ? 1 : 0).compareTo(b.material.blended ? 1 : 0),
    );
    final motion = moves ? _motion(clips, bones.keys.toList()) : null;
    final (middle, radius) = motion == null
        ? _ball(made)
        : _ballOf(made, motion);
    if (_maps(
      _under(_under(_json, 'extensions'), 'KHR_lights_punctual')['lights'],
    ).isNotEmpty) {
      _leftOut.add('lights');
    }
    return Model(
      made,
      pictures,
      middle,
      radius,
      motion: motion,
      leftOut: [..._leftOut],
    );
  }

  static (Vector3, double) _ball(List<ModelMesh> meshes) {
    final low = Vector3.all(double.infinity), high = -low;
    final p = Vector3.zero();
    void each(void Function() take) {
      for (final mesh in meshes) {
        final v = mesh.vertices;
        for (var i = 0; i < v.length; i += mesh.floats) {
          p.setValues(v[i], v[i + 1], v[i + 2]);
          take();
        }
      }
    }

    each(() {
      Vector3.min(low, p, low);
      Vector3.max(high, p, high);
    });
    final middle = (low + high) * 0.5;
    var radius = 0.0;
    each(() => radius = math.max(radius, p.distanceToSquared(middle)));
    return (middle, math.sqrt(radius));
  }

  /// The ball round every pose: a corner is always within the boxes of the
  /// bones it hangs on.
  static (Vector3, double) _ballOf(List<ModelMesh> meshes, Motion motion) {
    final boxes = <int, Aabb3>{};
    final p = Vector3.zero();
    for (final mesh in meshes) {
      final v = mesh.vertices;
      for (var i = 0; i < v.length; i += mesh.floats) {
        p.setValues(v[i], v[i + 1], v[i + 2]);
        for (var k = ModelMesh.still; k < mesh.floats; k++) {
          final bone = v[i + k].floor();
          if (v[i + k] == bone) continue;
          (boxes[bone] ??= Aabb3.minMax(p, p)).hullPoint(p);
        }
      }
    }
    final low = Vector3.all(double.infinity), high = -low;
    final corners = <Vector3>[];
    for (final MapEntry(key: bone, value: box) in boxes.entries) {
      final steps = bone == 0 ? 1 : motion.steps;
      for (var step = 0; step < steps; step++) {
        final m = step * motion.stride + bone * 12;
        for (var c = 0; c < 8; c++) {
          final x = (c & 1 == 0 ? box.min : box.max).x;
          final y = (c & 2 == 0 ? box.min : box.max).y;
          final z = (c & 4 == 0 ? box.min : box.max).z;
          double part(int row) {
            final at = m + row * 4, all = motion.matrices;
            return all[at] * x +
                all[at + 1] * y +
                all[at + 2] * z +
                all[at + 3];
          }

          final at = Vector3(part(0), part(1), part(2));
          corners.add(at);
          Vector3.min(low, at, low);
          Vector3.max(high, at, high);
        }
      }
    }
    final middle = (low + high) * 0.5;
    var radius = 0.0;
    for (final at in corners) {
      radius = math.max(radius, at.distanceToSquared(middle));
    }
    return (middle, math.sqrt(radius));
  }

  List<(String, List<Track>)> _clips(Set<String>? wanted) {
    final clips = <(String, List<Track>)>[];
    final numbers = <int, Float64List>{};
    Float64List read(int accessor, int width) =>
        numbers[accessor] ??= _read(accessor, width);
    for (final (i, json) in _maps(_json['animations']).indexed) {
      final name = json['name'] as String? ?? '$i';
      if (wanted != null && !wanted.contains(name)) continue;
      final samplers = _maps(json['samplers']);
      final tracks = <Track>[];
      for (final channel in _maps(json['channels'])) {
        final target = _object(channel['target']);
        final path = target['path'], node = target['node'];
        if (path == 'weights') _leftOut.add('animated morph targets');
        if (path == 'pointer') _leftOut.add('KHR_animation_pointer');
        if (node is! int ||
            path != 'translation' && path != 'rotation' && path != 'scale') {
          continue;
        }
        final sampler = samplers[channel['sampler']! as int];
        final times = read(sampler['input']! as int, 1);
        final track = Track(
          node,
          path! as String,
          times,
          read(sampler['output']! as int, path == 'rotation' ? 4 : 3),
          sampler['interpolation'] as String? ?? 'LINEAR',
        );
        if (times.isEmpty ||
            track.values.length <
                times.length *
                    (path == 'rotation' ? 4 : 3) *
                    (track.how == 'CUBICSPLINE' ? 3 : 1)) {
          throw FormatException('animation $name lacks some of its numbers');
        }
        tracks.add(track);
      }
      if (tracks.isNotEmpty) clips.add((name, tracks));
    }
    if (wanted != null) {
      for (final name in wanted) {
        if (clips.any((clip) => clip.$1 == name)) continue;
        throw FormatException('it has no animation $name');
      }
    }
    return clips;
  }

  /// The nodes that [clips] move, with all that hangs on them.
  Set<int> _moved(List<(String, List<Track>)> clips) {
    final moved = <int>{};
    void visit(int n) {
      if (moved.add(n)) _childrenOf(n).forEach(visit);
    }

    for (final (_, tracks) in clips) {
      for (final track in tracks) {
        visit(track.node);
      }
    }
    return moved;
  }

  Motion _motion(List<(String, List<Track>)> clips, List<_Bone> bones) {
    final still = _nodes.map(_local).toList();
    final parts = [for (final node in _nodes) _partsOf(node)];
    return bake(clips, (tracks, time) {
      final locals = [...still];
      final now = <int, List<Float64List>>{};
      for (final track in tracks) {
        final (t, r, s) = parts[track.node];
        final own = now[track.node] ??= [
          Float64List.fromList(t),
          Float64List.fromList(r),
          Float64List.fromList(s),
        ];
        track.at(
          time!,
          own[switch (track.path) {
            'translation' => 0,
            'rotation' => 1,
            _ => 2,
          }],
        );
      }
      for (final MapEntry(key: n, value: [t, r, s]) in now.entries) {
        locals[n] = _composed(t, r, s);
      }
      final worlds = _worlds(locals);
      return [
        Matrix4.identity(),
        for (final (:node, :inverse) in bones)
          inverse == null ? worlds[node]! : worlds[node]! * inverse as Matrix4,
      ];
    });
  }

  /// Where each node of the scene stands.
  Map<int, Matrix4> _worlds(List<Matrix4> locals) {
    final worlds = <int, Matrix4>{};
    void visit(int n, Matrix4 parent, bool hidden) {
      if (worlds.containsKey(n)) {
        throw const FormatException('a node has two parents');
      }
      hidden =
          hidden ||
          _under(
                _under(_nodes[n], 'extensions'),
                'KHR_node_visibility',
              )['visible'] ==
              false;
      if (hidden) _hidden.add(n);
      final world = worlds[n] = parent * locals[n] as Matrix4;
      for (final child in _childrenOf(n)) {
        visit(child, world, hidden);
      }
    }

    final scenes = _maps(_json['scenes']);
    final Iterable<int> roots;
    if (scenes.isEmpty) {
      final children = {
        for (var n = 0; n < _nodes.length; n++) ..._childrenOf(n),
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
      visit(root, Matrix4.identity(), false);
    }
    return worlds;
  }

  Iterable<int> _childrenOf(int n) => _list(_nodes[n]['children']).cast<int>();

  static Matrix4 _local(Map<String, Object?> node) {
    if (node['matrix'] case final List<Object?> m) {
      return Matrix4.fromList([for (final v in m) (v! as num).toDouble()]);
    }
    final (t, r, s) = _partsOf(node);
    return _composed(t, r, s);
  }

  static (List<double>, List<double>, List<double>) _partsOf(
    Map<String, Object?> node,
  ) => (
    _numbers(node['translation'], const [0, 0, 0]),
    _numbers(node['rotation'], const [0, 0, 0, 1]),
    _numbers(node['scale'], const [1, 1, 1]),
  );

  static Matrix4 _composed(List<double> t, List<double> r, List<double> s) =>
      Matrix4.compose(
        Vector3(t[0], t[1], t[2]),
        Quaternion(r[0], r[1], r[2], r[3]),
        Vector3(s[0], s[1], s[2]),
      );

  _Skin _skin(Map<String, Object?> json) {
    final joints = _list(json['joints']).cast<int>();
    final inverse = switch (json['inverseBindMatrices']) {
      final int a => _read(a, 16),
      _ => null,
    };
    return (
      joints: joints,
      inverse: [
        for (var j = 0; j < joints.length; j++)
          inverse == null
              ? Matrix4.identity()
              : Matrix4.fromList(inverse.sublist(j * 16, j * 16 + 16)),
      ],
    );
  }

  /// Where the mesh of [node] stands within it: once, or as often as
  /// EXT_mesh_gpu_instancing says.
  List<Matrix4> _instances(Map<String, Object?> node) {
    final attributes = _under(
      _under(_under(node, 'extensions'), 'EXT_mesh_gpu_instancing'),
      'attributes',
    );
    Float64List? read(String name, int width) => switch (attributes[name]) {
      final int a => _read(a, width),
      _ => null,
    };
    final t = read('TRANSLATION', 3), r = read('ROTATION', 4);
    final s = read('SCALE', 3);
    final count = t != null
        ? t.length ~/ 3
        : r != null
        ? r.length ~/ 4
        : (s?.length ?? 3) ~/ 3;
    return [
      for (var i = 0; i < count; i++)
        _composed(
          t?.sublist(i * 3, i * 3 + 3) ?? const [0, 0, 0],
          r?.sublist(i * 4, i * 4 + 4) ?? const [0, 0, 0, 1],
          s?.sublist(i * 3, i * 3 + 3) ?? const [1, 1, 1],
        ),
    ];
  }

  /// Adds a primitive to [part]. Its corners are put where [place] says, or
  /// where the matrices of [joints] do, and hung on [bones], the first where
  /// the file names none for a corner.
  void _add(
    Map<String, Object?> primitive,
    int material,
    _Part part,
    List<Object?> weights, {
    required Matrix4 place,
    required bool mirrored,
    List<Matrix4>? joints,
    List<int>? bones,
  }) {
    final mode = primitive['mode'] ?? 4;
    if (mode is! int || mode < 4) {
      _leftOut.add('points and lines');
      return;
    }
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
    for (final (i, target) in _maps(primitive['targets']).indexed) {
      final weight = i < weights.length ? _number(weights[i], 0) : 0.0;
      if (weight == 0) continue;
      for (final (name, to) in [('POSITION', positions), ('NORMAL', normals)]) {
        final more = target[name];
        if (more is! int || to == null) continue;
        final by = _read(more, 3);
        for (var k = 0; k < to.length; k++) {
          to[k] += by[k] * weight;
        }
      }
    }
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
    final hung = joints == null && (bones?.length ?? 0) < 2
        ? null
        : named('JOINTS_0');
    final jointOf = hung == null ? null : _read(hung, 4);
    final weightOf = hung == null ? null : _read(named('WEIGHTS_0')!, 4);
    if (hung != null && named('JOINTS_1') != null) {
      _leftOut.add('more than four joints a corner');
    }

    final triangles = _triangles(primitive, mode, count);
    final placed = Float64List(count * 3);
    final turned = Float64List(count * 3);
    final p = Vector3.zero(), n = Vector3.zero();
    final still = _normalMatrix(place);
    for (var i = 0; i < count; i++) {
      var stand = place;
      var lean = still;
      if (joints != null && jointOf != null) {
        stand = Matrix4.zero();
        var whole = 0.0;
        for (var k = 0; k < 4; k++) {
          whole += weightOf![i * 4 + k];
        }
        for (var k = 0; k < 4; k++) {
          final weight = weightOf![i * 4 + k] / (whole > 0 ? whole : 1);
          if (weight == 0) continue;
          final joint = joints[jointOf[i * 4 + k].toInt()].storage;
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
    if (mirrored) {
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
      if (part.floats == ModelMesh.still) return;
      const most = 0.999;
      if (bones != null && jointOf != null) {
        for (var k = 0; k < 4; k++) {
          final share = weightOf![i * 4 + k].clamp(0.0, 1.0);
          // Too small a share would round to none beside a large number.
          part._vertices[at + ModelMesh.still + k] = share < 0.002
              ? 0
              : bones[jointOf[i * 4 + k].toInt()] + share * most;
        }
      } else {
        part._vertices[at + ModelMesh.still] = (bones?.first ?? 0) + most;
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
    Vector3 cornerAt(int i) =>
        Vector3(placed[i * 3], placed[i * 3 + 1], placed[i * 3 + 2]);
    for (var t = 0; t + 2 < triangles.length; t += 3) {
      final a = cornerAt(triangles[t]);
      final flat = (cornerAt(triangles[t + 1]) - a).cross(
        cornerAt(triangles[t + 2]) - a,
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
    final surface = _surface(json);
    for (final texture in [
      surface['baseColorTexture'],
      surface['metallicRoughnessTexture'],
      json['emissiveTexture'],
      json['normalTexture'],
      json['occlusionTexture'],
    ]) {
      if (texture is Map<String, Object?>) return _placeOf(texture);
    }
    return (0, const [1, 0, 0, 0, 1, 0]);
  }

  /// The metallic and rough surface of a material, or what comes nearest to
  /// the glossy one that older files have.
  static Map<String, Object?> _surface(Map<String, Object?> json) {
    final old = _under(
      _under(json, 'extensions'),
      'KHR_materials_pbrSpecularGlossiness',
    );
    if (old.isEmpty || json['pbrMetallicRoughness'] != null) {
      return _under(json, 'pbrMetallicRoughness');
    }
    return {
      'baseColorFactor': old['diffuseFactor'],
      'baseColorTexture': old['diffuseTexture'],
      'metallicFactor': 0,
      'roughnessFactor': 1 - _number(old['glossinessFactor'], 1) * 0.6,
    };
  }

  static (int, List<double>) _placeOf(Map<String, Object?> texture) {
    final move = _under(_under(texture, 'extensions'), 'KHR_texture_transform');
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

  /// From the place [from] of a texture to the place [to].
  static List<double>? _between(List<double> from, List<double> to) {
    final [a, b, c, d, e, f] = from;
    final whole = a * e - b * d;
    if (whole == 0) return null;
    final [p, q, r, s, t, u] = to;
    final pa = (p * e - q * d) / whole, pb = (q * a - p * b) / whole;
    final sa = (s * e - t * d) / whole, sb = (t * a - s * b) / whole;
    return [pa, pb, r - pa * c - pb * f, sa, sb, u - sa * c - sb * f];
  }

  ModelMaterial _material(int m, int Function(int? image, int? shade) picture) {
    final json = _materialOf(m);
    final surface = _surface(json);
    final more = _under(json, 'extensions');
    final (set, place) = _placing(m);
    for (final name in more.keys) {
      if (name.startsWith('KHR_materials_') && !_drawn.contains(name)) {
        _leftOut.add(name);
      }
    }

    // A corner holds one place on a texture.
    Map<String, Object?>? here(Object? json, String what) {
      if (json is! Map<String, Object?>) return null;
      final (own, at) = _placeOf(json);
      if (own == set && _same(at, place)) return json;
      _leftOut.add('$what texture placed otherwise than the first');
      return null;
    }

    final surfaceTexture = here(
      surface['metallicRoughnessTexture'],
      'a surface',
    );
    final shadeTexture = here(json['occlusionTexture'], 'an occlusion');
    final emissive = here(json['emissiveTexture'], 'an emissive');
    final strength = _number(
      _under(more, 'KHR_materials_emissive_strength')['emissiveStrength'],
      1,
    );
    final glass = _under(more, 'KHR_materials_transmission');
    final roughness = _number(surface['roughnessFactor'], 1);
    // Light that is scattered on its way shows no more of what is behind.
    var through = more.containsKey('KHR_materials_scatter')
        ? 0.0
        : _number(glass['transmissionFactor'], 0) * (1 - roughness * 0.5);
    if (through > 0 && glass['transmissionTexture'] != null) {
      through = 0;
      _leftOut.add('a texture of transmission');
    }
    final mode = json['alphaMode'];
    final base = _numbers(surface['baseColorFactor'], const [1, 1, 1, 1]);
    final volume = _under(more, 'KHR_materials_volume');
    final far = _number(volume['attenuationDistance'], 0);
    if (through > 0 && far > 0) {
      final deep = math.min(_number(volume['thicknessFactor'], 0) / far, 2);
      final left = _numbers(volume['attenuationColor'], const [1, 1, 1]);
      for (var k = 0; k < 3; k++) {
        base[k] *= math.pow(left[k], deep);
      }
    }
    if (_under(
          more,
          'KHR_materials_pbrSpecularGlossiness',
        ).containsKey('specularGlossinessTexture') &&
        json['pbrMetallicRoughness'] == null) {
      _leftOut.add('a specular texture');
    }

    List<double>? bumpPlace;
    final normal = json['normalTexture'];
    if (normal is Map<String, Object?>) {
      final (own, at) = _placeOf(normal);
      if (own == set) bumpPlace = _between(place, at);
      if (bumpPlace == null) {
        _leftOut.add('a normal texture on other corners than the first');
      }
    }
    final surfaceImage = _sourceOf(surfaceTexture);
    final shadeImage = _sourceOf(shadeTexture);
    ModelTexture? worn(Map<String, Object?>? json) =>
        json == null ? null : _texture(json, (image) => picture(image, null));
    return ModelMaterial(
      base: base,
      // A factor without its texture would light, or gild, all of it.
      emissive: [
        for (final part in _numbers(json['emissiveFactor'], const [0, 0, 0]))
          emissive == null && json['emissiveTexture'] != null
              ? 0
              : part * strength,
      ],
      metalness:
          surfaceTexture == null && surface['metallicRoughnessTexture'] != null
          ? 0
          : _number(surface['metallicFactor'], 1),
      roughness: roughness,
      occlusion: shadeImage == null ? 0 : _number(shadeTexture!['strength'], 1),
      cutoff: mode == 'MASK' ? _number(json['alphaCutoff'], 0.5) : -1,
      blended: mode == 'BLEND' || through > 0,
      through: through,
      bothSides: json['doubleSided'] == true,
      unlit: more.containsKey('KHR_materials_unlit'),
      tinted: _tinted?.contains(json['name']) ?? true,
      baseMap: worn(here(surface['baseColorTexture'], 'a colour')),
      surfaceMap: shadeImage == null || shadeImage == surfaceImage
          ? worn(surfaceTexture)
          : _texture(
              surfaceTexture ?? shadeTexture!,
              (_) => picture(surfaceImage, shadeImage),
            ),
      emissiveMap: worn(emissive),
      normalMap: bumpPlace == null
          ? null
          : worn(normal! as Map<String, Object?>),
      bumps: _number(_under(json, 'normalTexture')['scale'], 1),
      bumpPlace: bumpPlace ?? const [1, 0, 0, 0, 1, 0],
    );
  }

  static bool _same(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > 1e-6) return false;
    }
    return true;
  }

  int? _sourceOf(Map<String, Object?>? json) {
    if (json == null) return null;
    final texture = _maps(_json['textures'])[json['index']! as int];
    final webp = _under(_under(texture, 'extensions'), 'EXT_texture_webp');
    final source = webp['source'] ?? texture['source'];
    return source is int ? source : null;
  }

  ModelTexture? _texture(
    Map<String, Object?> json,
    int Function(int image) pictureOf,
  ) {
    final source = _sourceOf(json);
    if (source == null) return null;
    final texture = _maps(_json['textures'])[json['index']! as int];
    final sampler = switch (texture['sampler']) {
      final int s => _maps(_json['samplers'])[s],
      _ => const <String, Object?>{},
    };
    return (
      image: pictureOf(source),
      x: Edge.of(sampler['wrapS']),
      y: Edge.of(sampler['wrapT']),
      smooth: sampler['magFilter'] != 9728,
    );
  }
}

/// A node that corners hang on, by way of [inverse] where a skin gives one.
typedef _Bone = ({int node, Matrix4? inverse});

typedef _Skin = ({List<int> joints, List<Matrix4> inverse});

/// The corners and triangles of one material as they gather.
class _Part {
  _Part(this.floats) : _vertices = Float32List(1024 * floats);

  final int floats;
  Float32List _vertices;
  Uint32List _indices = Uint32List(4096);
  int corners = 0, indexCount = 0;

  Float32List get vertices => _vertices.sublist(0, corners * floats);
  Uint32List get indices => Uint32List.sublistView(_indices, 0, indexCount);

  /// Room for one more corner, and where it begins.
  int corner() {
    final at = corners++ * floats;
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
