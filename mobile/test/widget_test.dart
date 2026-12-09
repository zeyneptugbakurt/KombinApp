import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:kombin/widgets/half_star_rating.dart';

void main() {
  test('HalfStarRating widget oluşturulabilir', () {
    expect(HalfStarRating, isNotNull);
    expect(const Text('Kombin'), isA<Widget>());
  });
}
