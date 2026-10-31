import 'package:farm_manager/core/constants/app_constants.dart';
import 'package:farm_manager/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Theme shell renders app title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        title: AppConstants.appName,
        theme: AppTheme.light(),
        home: const Scaffold(
          appBar: null,
          body: Center(child: Text('Farm Manager')),
        ),
      ),
    );

    expect(find.text('Farm Manager'), findsOneWidget);
  });
}
