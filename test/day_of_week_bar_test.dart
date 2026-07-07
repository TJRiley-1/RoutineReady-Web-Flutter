import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routine_ready/data/preset_themes.dart';
import 'package:routine_ready/widgets/display/day_of_week_bar.dart';

void main() {
  testWidgets('renders all five weekdays for every preset theme',
      (tester) async {
    for (final theme in presetThemes.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DayOfWeekBar(theme: theme, height: 56),
          ),
        ),
      );
      for (final day in [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
      ]) {
        expect(
          find.textContaining(RegExp(day, caseSensitive: false),
              findRichText: true),
          findsOneWidget,
          reason: '$day missing for theme ${theme.id}',
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('lays out without overflow at ultra-wide and monitor sizes',
      (tester) async {
    final theme = presetThemes.values.first;
    for (final size in const [Size(2560, 400), Size(1920, 1080)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                DayOfWeekBar(theme: theme, height: 56),
                const Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: 'overflow at $size');
    }
    tester.view.resetPhysicalSize();
  });
}
