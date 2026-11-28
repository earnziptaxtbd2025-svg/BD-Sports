import 'dart:math';

import 'package:bd_sports/core/util/uuid.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('format and version bits', () {
    final id = newUuid();
    expect(isUuid(id), isTrue);
    expect(id[14], '4');
    expect('89ab'.contains(id[19]), isTrue);
    expect(id.length, 36);
  });

  test('unique', () {
    final ids = {for (var i = 0; i < 2000; i++) newUuid()};
    expect(ids.length, 2000);
  });

  test('seeded random is repeatable', () {
    expect(newUuid(Random(1)), newUuid(Random(1)));
    expect(isUuid('nope'), isFalse);
    expect(isUuid(null), isFalse);
  });
}
