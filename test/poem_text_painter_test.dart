import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/image_builder/core/font_family.dart';
import 'package:heartry/image_builder/widgets/poem_image_text.dart';

void main() {
  group('PoemTextPainter.shouldRepaint', () {
    PoemTextPainter buildPainter({
      Delta? poem,
      String? title = 'Title',
      String? poet = 'Poet',
      double scale = 1.0,
      Color color = Colors.white,
      FontFamily fontFamily = FontFamily.caveat,
    }) {
      return PoemTextPainter(
        poem: poem ?? (Delta()..insert('Line 1\n')),
        title: title,
        poet: poet,
        scale: scale,
        color: color,
        fontFamily: fontFamily,
      );
    }

    test('returns false when all properties are equal', () {
      final previous = buildPainter();
      final next = buildPainter();

      expect(next.shouldRepaint(previous), isFalse);
    });

    test('returns true when fontFamily changes', () {
      final previous = buildPainter(fontFamily: FontFamily.caveat);
      final next = buildPainter(fontFamily: FontFamily.lato);

      expect(next.shouldRepaint(previous), isTrue);
    });

    test('returns true when color changes', () {
      final previous = buildPainter(color: Colors.white);
      final next = buildPainter(color: Colors.black);

      expect(next.shouldRepaint(previous), isTrue);
    });
  });
}
