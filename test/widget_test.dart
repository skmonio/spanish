import 'package:flutter_test/flutter_test.dart';
import 'package:spans/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SpansApp());
    expect(find.text('Spans 🇪🇸'), findsNothing); // header loads async
  });
}
