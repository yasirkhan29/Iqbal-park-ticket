import 'package:flutter_test/flutter_test.dart';
import 'package:parkpass/main.dart';

void main() {
  testWidgets('shows ParkPass login screen', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(find.text('Iqbal Park'), findsOneWidget);
    expect(find.text('STAFF\nLOGIN'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
