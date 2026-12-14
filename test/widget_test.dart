import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:performax/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('PerformxApp renders MainShell and Track tab',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: PerformxApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Focus'), findsOneWidget);
    expect(find.text('Track'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);

    await tester.tap(find.text('Track'));
    await tester.pumpAndSettle();

    expect(find.text('Consistency & Heatmap'), findsOneWidget);
  });
}
