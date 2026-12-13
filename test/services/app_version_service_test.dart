import 'package:dgputt/services/app_version/app_version_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  int compare(String a, String b) => AppVersionService.compareVersions(a, b);

  test('equal versions', () {
    expect(compare('5.9.18', '5.9.18'), 0);
    expect(compare('5.9.18+330', '5.9.18'), 0);
  });

  test('older and newer versions', () {
    expect(compare('5.9.17', '5.9.18'), isNegative);
    expect(compare('5.10.0', '5.9.18'), isPositive);
    expect(compare('6.0.0', '5.99.99'), isPositive);
    expect(compare('5.9', '5.9.1'), isNegative);
  });
}
