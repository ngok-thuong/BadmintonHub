import 'package:badminton_hub/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

void main() {
  testWidgets('app boots to splash', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false; // fonts are bundled in assets/google_fonts
    await tester.pumpWidget(const ProviderScope(child: SmashClubApp()));
    await tester.pump(); // first splash frame
    // Bundled fonts load asynchronously; let them finish so the font-change relayout happens inside the test.
    await tester.runAsync(() => GoogleFonts.pendingFonts());
    await tester.pump();
    expect(find.byType(SmashClubApp), findsOneWidget);

    // Splash dùng nhiều flutter_animate delay (Future.delayed) -> các one-shot timer này
    // phải chạy hết, nếu không teardown báo "pending timers". Pump qua khoảng thời gian
    // dài hơn delay lớn nhất (~2s) để xả sạch.
    await tester.pump(const Duration(seconds: 3));
  });
}
