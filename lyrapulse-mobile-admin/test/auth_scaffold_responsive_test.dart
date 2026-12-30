import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lyra_admin/app/modules/auth/auth_scaffold.dart';

void main() {
  testWidgets('login panel remains scrollable on small mobile screens', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;

    for (final size in const [Size(320, 568), Size(390, 844), Size(430, 932)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        const MaterialApp(
          home: AuthScaffold(
            child: SizedBox(
              height: 500,
              child: Text('Scrollable sign-in content'),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    }
  });
}
