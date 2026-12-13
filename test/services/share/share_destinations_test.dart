import 'dart:io';

import 'package:dgputt/services/share/share_destinations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShareDestinations.storySharingSupported', () {
    test('reports support only for Android and iOS', () {
      // The unit-test host is neither Android nor iOS, so direct Story sharing
      // is unsupported here and callers should hide those destinations.
      final expected = Platform.isAndroid || Platform.isIOS;
      expect(ShareDestinations.storySharingSupported, expected);
      expect(ShareDestinations.storySharingSupported, isFalse);
    });
  });
}
