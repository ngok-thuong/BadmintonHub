import 'package:badminton_hub/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('app boots to splash', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: SmashClubApp()));
    await tester.pump(); // first splash frame
    expect(find.byType(SmashClubApp), findsOneWidget);

    // Splash dùng nhiều flutter_animate delay (Future.delayed) -> các one-shot timer này
    // phải chạy hết, nếu không teardown báo "pending timers". Pump qua khoảng thời gian
    // dài hơn delay lớn nhất (~2s) để xả sạch.
    await tester.pump(const Duration(seconds: 3));
  });
}
