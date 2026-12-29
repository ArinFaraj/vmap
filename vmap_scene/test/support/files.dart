import 'dart:convert';
import 'dart:typed_data';

/// The JSON of a file whose one buffer is [bytes], with the views and
/// accessors [more] brings.
Map<String, Object?> gltf(
  Map<String, Object?> more, {
  List<int>? bytes,
  String? uri,
}) => {
  'asset': {'version': '2.0'},
  if (bytes != null)
    'buffers': [
      {
        'byteLength': bytes.length,
        'uri':
            uri ??
            'data:application/octet-stream;base64,${base64Encode(bytes)}',
      },
    ],
  ...more,
};

Uint8List fileOf(Map<String, Object?> json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

Uint8List floats(List<double> values) =>
    Uint8List.sublistView(Float32List.fromList(values));

/// One triangle, a metre each way, in the plane of x and y.
const triangle = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0];

/// A file of one mesh that [nodes] place, [triangle] where [corners] is not
/// given.
Map<String, Object?> meshFile({
  List<double> corners = triangle,
  List<Map<String, Object?>> nodes = const [
    {'mesh': 0},
  ],
  Map<String, Object?> primitive = const {},
  Map<String, Object?> more = const {},
}) => gltf(bytes: floats(corners), {
  'nodes': nodes,
  'meshes': [
    {
      'primitives': [
        {
          'attributes': {'POSITION': 0},
          ...primitive,
        },
      ],
    },
  ],
  'accessors': [
    {
      'bufferView': 0,
      'componentType': 5126,
      'count': corners.length ~/ 3,
      'type': 'VEC3',
    },
  ],
  'bufferViews': [
    {'buffer': 0, 'byteLength': corners.length * 4},
  ],
  ...more,
});

/// Gives [json] an animation called [name] that moves [path] of [node], with
/// numbers in a buffer of their own.
Map<String, Object?> animate(
  Map<String, Object?> json, {
  required String name,
  required List<double> times,
  required List<double> values,
  int node = 0,
  String path = 'translation',
  String? how,
}) {
  final buffers = [...json['buffers']! as List];
  final views = [...json['bufferViews']! as List];
  final accessors = [...json['accessors']! as List];
  int add(List<double> numbers, String type, int width) {
    final bytes = floats(numbers);
    buffers.add({
      'byteLength': bytes.length,
      'uri': 'data:application/octet-stream;base64,${base64Encode(bytes)}',
    });
    views.add({'buffer': buffers.length - 1, 'byteLength': bytes.length});
    accessors.add({
      'bufferView': views.length - 1,
      'componentType': 5126,
      'count': numbers.length ~/ width,
      'type': type,
    });
    return accessors.length - 1;
  }

  final input = add(times, 'SCALAR', 1);
  final output = path == 'rotation'
      ? add(values, 'VEC4', 4)
      : add(values, 'VEC3', 3);
  return {
    ...json,
    'buffers': buffers,
    'bufferViews': views,
    'accessors': accessors,
    'animations': [
      ...?json['animations'] as List?,
      {
        'name': name,
        'channels': [
          {
            'sampler': 0,
            'target': {'node': node, 'path': path},
          },
        ],
        'samplers': [
          {'input': input, 'output': output, 'interpolation': ?how},
        ],
      },
    ],
  };
}
