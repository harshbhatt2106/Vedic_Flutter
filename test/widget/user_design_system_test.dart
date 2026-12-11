import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../lib/app/theme/app_theme.dart';
import '../../lib/features/user/presentation/widgets/user_design_system.dart';

void main() {
  testWidgets('User dashboard building blocks fit a narrow phone viewport', (tester) async {
    await tester.view.setPhysicalSize(const Size(320, 640));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          backgroundColor: AppPalette.background,
          body: const SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UserSectionHeader(
                  title: 'Your partner preferences and profile activity',
                  subtitle: 'A concise overview of your VedicVivah journey.',
                  trailing: UserStatusPill(label: 'PROFILE COMPLETE'),
                ),
                UserSurfaceCard(
                  child: Text('Responsive surface content'),
                ),
                UserEmptyState(
                  icon: Icons.favorite_outline,
                  title: 'No saved profiles yet',
                  message: 'Profiles you shortlist will appear here.',
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Responsive surface content'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('User dashboard building blocks remain balanced on a wider phone', (tester) async {
    await tester.view.setPhysicalSize(const Size(430, 932));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: const Padding(
            padding: EdgeInsets.all(18),
            child: UserSectionHeader(
              title: 'Latest updates',
              subtitle: 'Recent activity on your account',
              trailing: UserStatusPill(label: '3 NEW'),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Latest updates'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
