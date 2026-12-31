import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/app/app.dart';

void main() {
  testWidgets('app opens with the Tasks screen', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: PlannerApp()));
    expect(find.text('Tasks: Friend A builds this'), findsOneWidget);
  });
}
