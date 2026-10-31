import 'package:farm_manager/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App shell renders home title', (tester) async {
    await tester.pumpWidget(const FarmManagerApp());
    await tester.pumpAndSettle();

    expect(find.text('Farm Manager'), findsOneWidget);
    expect(find.text('Milestone 1 scaffold'), findsOneWidget);
  });
}
