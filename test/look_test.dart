import 'package:flutter_test/flutter_test.dart';
import 'package:vmap/src/style/style.dart';
import 'package:vmap/src/style/style_model.dart';

void main() {
  test('buildings lie flat from above and rise with zoom and pitch', () {
    final look = StyleSheet.compile(VmapStyle.light.document!).look!;
    expect(look.standing(14, 60), 0);
    expect(look.standing(16, 0), 0);
    expect(look.standing(16, 12), 0);
    expect(look.standing(16, 60), 1);
    final some = look.standing(14.7, 60);
    expect(some, closeTo(0.5, 0.01));
    expect(look.standing(14.7, 23.5), lessThan(some));
  });

  test('a source is wanted with its buildings only once they stand', () {
    final built = StyleSheet.compile(VmapStyle.light.document!);
    expect(built.raises(0, 16, 0), isFalse);
    expect(built.raises(0, 14, 60), isFalse);
    expect(built.raises(0, 16, 60), isTrue);
    final document = {...VmapStyle.light.document!}..remove('metadata');
    expect(StyleSheet.compile(document).raises(0, 14, 0), isTrue);
  });

  test('street names of the built in styles hide behind buildings', () {
    for (final style in [VmapStyle.light, VmapStyle.dark]) {
      final sheet = StyleSheet.compile(style.document!);
      expect(
        {
          for (final s in sheet.symbols)
            if (s.hiddenByBuildings) s.id,
        },
        {'road-minor', 'road-secondary', 'road-primary', 'road-highway'},
      );
    }
  });

  test('a style of the app has no look', () {
    final document = {...VmapStyle.light.document!}..remove('metadata');
    expect(StyleSheet.compile(document).look, isNull);
  });
}
