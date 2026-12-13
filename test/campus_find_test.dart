import 'package:campus_find/campus_find.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader('Plus Jakarta Sans')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'))).load();
  });
  Future<void> start(WidgetTester t, double width) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(width, 840);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(const MaterialApp(home: CampusFind()));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('filter, search by location and save across restarts', (t) async {
    await start(t, 390);
    await tap(t, find.widgetWithText(ChoiceChip, 'Found'));
    expect(find.text('Black headphones'), findsNothing);
    await t.enterText(find.byType(TextField), 'center');
    await t.pumpAndSettle();
    expect(find.text('Sage water bottle'), findsOneWidget);
    expect(find.text('White AirPods'), findsNothing);
    await tap(t, find.byTooltip('Save item').first);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const MaterialApp(home: CampusFind()));
    await t.pumpAndSettle();
    await tap(t, find.text('Saved').first);
    expect(find.text('Sage water bottle'), findsOneWidget);
    expect(find.text('White AirPods'), findsNothing);
    await tap(t, find.byTooltip('Remove from saved').first);
    expect(find.text('No saved items'), findsOneWidget);
  });
  testWidgets('validate, post, open, return and delete a report', (t) async {
    await start(t, 1280);
    await tap(t, find.text('Report item'));
    await tap(t, find.text('Post report'));
    expect(find.text('Required'), findsNWidgets(3));
    await tap(t, find.text('I found it'));
    for (final e
        in {
          'title': 'Pink pencil case',
          'location': 'Study hall',
          'description': 'Canvas with a white zip',
          'contact': 'me@example.org',
        }.entries) {
      await t.enterText(find.byKey(ValueKey(e.key)), e.value);
    }
    await tap(t, find.text('Post report'));
    expect(find.text('Pink pencil case'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('open-Pink pencil case')));
    expect(find.text('Canvas with a white zip'), findsOneWidget);
    await tap(t, find.text('Mark as returned'));
    expect(find.text('Pink pencil case'), findsNothing);
    await tap(t, find.text('My reports'));
    expect(find.text('Returned'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('open-Pink pencil case')));
    await tap(t, find.text('Delete report'));
    await tap(t, find.text('Delete permanently'));
    expect(find.text('No reports yet'), findsOneWidget);
  });
  testWidgets('narrow and tablet widths have no layout errors', (t) async {
    await start(t, 320);
    for (final width in [
      320.0,
      360.0,
      430.0,
      690.0,
      760.0,
      800.0,
      1010.0,
      1440.0,
    ]) {
      t.view.physicalSize = Size(width, 740);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'width $width');
    }
  });
}
