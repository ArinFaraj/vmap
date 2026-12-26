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
