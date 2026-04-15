import 'package:challenger/app/challenger_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  testWidgets('Home shows Challenger title', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: ChallengerApp()));

    await tester.pumpAndSettle();
    expect(find.text('Challenger'), findsOneWidget);
  });
}
