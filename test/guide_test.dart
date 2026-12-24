import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:blujem/ui/theme.dart';
import 'package:blujem/ui/widgets/guide.dart';

void main() {
  Widget app(Widget home) => MaterialApp(theme: buildTheme(Brightness.dark), home: home);

  testWidgets('the tour has five short slides and ends on Let\'s play', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 667 * 3); // a small phone
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(app(const TourScreen()));
    expect(find.text('Unscramble 4 words'), findsOneWidget);
    for (final title in ['Circled letters', 'Find the final answer', 'Stuck? Get help', 'How you score']) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'no overflow on "$title"');
    }
    expect(find.text('Full cartoon, with its words (once)'), findsNothing); // that is slide 4
    expect(find.text("Let's play!"), findsOneWidget);
  });

  testWidgets('the tour shows once on a new phone, never again', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    late BuildContext ctx;
    await tester.pumpWidget(app(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    await tester.runAsync(SharedPreferences.getInstance);
    unawaited(showTourIfNew(ctx));
    await tester.pumpAndSettle();
    expect(find.byType(TourScreen), findsOneWidget);
    Navigator.of(ctx).pop();
    await tester.pumpAndSettle();
    unawaited(showTourIfNew(ctx));
    await tester.pumpAndSettle();
    expect(find.byType(TourScreen), findsNothing);
  });

  testWidgets('the ? sheet lists the help costs and the points, short', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 667 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late BuildContext ctx;
    await tester.pumpWidget(app(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    unawaited(showGuideSheet(ctx, pointsOn: true));
    await tester.pumpAndSettle();
    expect(find.text('Need help?'), findsOneWidget);
    expect(find.text('−8'), findsOneWidget);
    expect(find.text('Show the tour again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
