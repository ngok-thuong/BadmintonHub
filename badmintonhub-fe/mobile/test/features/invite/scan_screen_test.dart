import 'package:badminton_hub/features/invite/presentation/scan_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;

import '../sessions/harness.dart';

void main() {
  testWidgets('manual code (signed in) is checked with GET /invites/{code}, then opens /s/<code>', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/invites/HJK7M2') return (200, invitePreviewJson(code: 'HJK7M2'));
      return err(404, 'INVITE_NOT_FOUND', 'Không tìm thấy mã. Kiểm tra lại 6 ký tự.');
    });
    await pumpHost(tester, hostScreen(const ScanScreen(), apiOverrides(a), joinRoute: false));
    await settle(tester, frames: 10);

    await tester.enterText(find.byType(TextField), 'ZZZZZZ');
    await settle(tester, frames: 3);
    expect(find.text('Không tìm thấy mã ZZZZZZ'), findsOneWidget);
    await settle(tester, frames: 12); // field resets

    await tester.enterText(find.byType(TextField), 'HJK7M2');
    await settle(tester, frames: 3);
    expect(a.hits('GET', '/invites/HJK7M2'), hasLength(1));
    expect(find.text('Giao lưu tối Thứ 5'), findsWidgets, reason: 'locked card shows the server name');
    await settle(tester, frames: 20);
    expect(find.text('ROUTE /s/HJK7M2'), findsOneWidget);
    await teardownScreen(tester);
  });

  testWidgets('signed in: no CANON demo scan buttons (their codes only exist in the prototype)', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const ScanScreen(), apiOverrides(a), joinRoute: false));
    await settle(tester, frames: 10);
    expect(find.text('Q7SMSH'), findsNothing);
    expect(find.text('8QXK2M'), findsNothing);
    expect(find.byType(TextField), findsOneWidget, reason: 'manual code entry stays');
    await teardownScreen(tester);
  });

  testWidgets('preview: scanned club link goes straight to /c/<code> without a lookup', (tester) async {
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const ScanScreen(), apiOverrides(a, signedIn: false), joinRoute: false));
    await settle(tester, frames: 10);
    await tester.tap(find.text('Q7SMSH'));
    await settle(tester, frames: 30);
    expect(find.text('ROUTE /c/Q7SMSH'), findsOneWidget);
    expect(a.calls, isEmpty);
    await teardownScreen(tester);
  });
}
