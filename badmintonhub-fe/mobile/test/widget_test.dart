import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:badminton_hub/main.dart';

void main() {
  testWidgets('App renders BadmintonHub home', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: BadmintonHubApp()));
    await tester.pumpAndSettle();

    expect(find.text('BadmintonHub'), findsWidgets);
  });
}
