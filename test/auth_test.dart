import 'package:campus_find/auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(430, 800),
    Map<String, Object> stored = const {},
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues(stored);
    await tester.pumpWidget(
      MaterialApp(
        home: CampusAuthGate(
          builder: (context, email, signOut) => Text('secret board $email'),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the gate only opens for a WMSU email', (tester) async {
    await open(tester);
    expect(find.textContaining('secret board'), findsNothing);

    await tester.enterText(find.byType(TextFormField), 'student@gmail.com');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('secret board'), findsNothing);
    expect(find.text('Use your @wmsu.edu.ph email'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'student@wmsu.edu.ph');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('secret board student@wmsu.edu.ph'), findsOneWidget);
  });

  testWidgets('the gate remembers a WMSU account on this device', (
    tester,
  ) async {
    await open(
      tester,
      stored: {'campusfind:local-account': 'student@wmsu.edu.ph'},
    );
    expect(find.text('secret board student@wmsu.edu.ph'), findsOneWidget);
  });

  testWidgets('the sign-in screen fits a narrow phone', (tester) async {
    await open(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
  });
}
