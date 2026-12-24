import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/fork/safe_area.dart';

void main() {
  test('off the web there is no extra inset', () => expect(webSafeBottom(), 0));
}
