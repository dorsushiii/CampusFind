import 'package:campus_find/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only WMSU email addresses are accepted', () {
    expect(isCampusEmail('student@wmsu.edu.ph'), isTrue);
    expect(isCampusEmail('STUDENT@WMSU.EDU.PH'), isTrue);
    expect(isCampusEmail('student@gmail.com'), isFalse);
    expect(isCampusEmail('student@sub.wmsu.edu.ph'), isFalse);
    expect(isCampusEmail('student@wmsu.edu.ph.evil.com'), isFalse);
    expect(isCampusEmail('a@b@wmsu.edu.ph'), isFalse);
    expect(isCampusEmail(''), isFalse);
    expect(isCampusEmail(null), isFalse);
  });

  testWidgets('the gate hides the board until Firebase is configured', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CampusAuthGate(
          builder: (context, email, signOut) => const Text('secret board'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Firebase is not configured'), findsOneWidget);
    expect(find.text('secret board'), findsNothing);
  });

  testWidgets('the setup screen fits a narrow phone', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: CampusAuthGate(
          builder: (context, email, signOut) => const Text('secret board'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
