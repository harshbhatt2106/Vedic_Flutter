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
