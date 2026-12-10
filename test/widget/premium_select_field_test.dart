import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/app/theme/app_theme.dart';
import '../../lib/core/widgets/premium_select_field.dart';

void main() {
  testWidgets('small option sets open an anchored menu and return the selection', (tester) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: StatefulBuilder(
                builder: (context, setState) => PremiumSelectField<String>(
                  label: 'Status',
                  value: selected,
                  options: const [
                    PremiumSelectOption(value: 'active', label: 'Active'),
                    PremiumSelectOption(value: 'inactive', label: 'Inactive'),
                  ],
                  onChanged: (value) => setState(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Select Status'));
    await tester.pumpAndSettle();
    expect(find.text('Active'), findsOneWidget);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    expect(selected, 'active');
  });

  testWidgets('long option sets open a searchable sheet and filter locally', (tester) async {
    int? selected;
    final options = List.generate(
      12,
      (index) => PremiumSelectOption<int>(
        value: index,
        label: 'Location $index',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: StatefulBuilder(
                builder: (context, setState) => PremiumSelectField<int>(
                  label: 'City',
                  value: selected,
                  options: options,
                  onChanged: (value) => setState(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Select City'));
    await tester.pumpAndSettle();
    expect(find.text('Select City'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Location 11');
    await tester.pumpAndSettle();
    expect(find.text('Location 11'), findsOneWidget);
    expect(find.text('Location 1'), findsNothing);

    await tester.tap(find.text('Location 11'));
    await tester.pumpAndSettle();
    expect(selected, 11);
  });

  testWidgets('standard and compact fields respect shared minimum heights', (tester) async {
    await tester.view.setPhysicalSize(const Size(640, 1280));
    await tester.view.setDevicePixelRatio(2);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                PremiumSelectField<String>(
                  label: 'Standard',
                  value: null,
                  options: const [],
                  onChanged: (_) {},
                ),
                PremiumSelectField<String>(
                  label: 'Compact',
                  value: null,
                  options: const [],
                  onChanged: (_) {},
                  compact: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final fields = tester.widgetList<PremiumSelectField<String>>(
      find.byType(PremiumSelectField<String>),
    ).toList();
    expect(fields, hasLength(2));
    final decorators = tester.widgetList<InputDecorator>(find.byType(InputDecorator)).toList();
    expect(decorators, hasLength(2));
    expect(tester.getSize(find.byWidget(decorators[0])).height,
        greaterThanOrEqualTo(PremiumSelectDimensions.standardHeight));
    expect(tester.getSize(find.byWidget(decorators[1])).height,
        greaterThanOrEqualTo(PremiumSelectDimensions.compactHeight));
    expect(tester.takeException(), isNull);
  });

  testWidgets('anchored dropdown remains within a narrow viewport', (tester) async {
    await tester.view.setPhysicalSize(const Size(320, 640));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: PremiumSelectField<String>(
              label: 'Status',
              value: null,
              options: const [
                PremiumSelectOption(value: 'active', label: 'Active'),
                PremiumSelectOption(value: 'inactive', label: 'Inactive'),
              ],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Select Status'));
    await tester.pumpAndSettle();
    expect(find.text('Active'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('disabled fields do not open a selection overlay', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: PremiumSelectField<String>(
            label: 'State',
            value: null,
            enabled: false,
            options: [
              PremiumSelectOption(value: 'GJ', label: 'Gujarat'),
            ],
            onChanged: null,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Select State'));
    await tester.pumpAndSettle();
    expect(find.text('Gujarat'), findsNothing);
  });
}
