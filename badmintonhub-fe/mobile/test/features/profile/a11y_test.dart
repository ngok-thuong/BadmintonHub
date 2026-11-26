// T-6 (a11y): the step-up code field is reachable by screen readers, and the fund hero balance reads as one value.
import 'package:badminton_hub/features/club/presentation/widgets/step_up_sheet.dart';
import 'package:badminton_hub/features/wallet/presentation/wallet_screen.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold;

import '../sessions/harness.dart';

void main() {
  testWidgets('step-up: the invisible code field is in the semantics tree, labelled, and typing still works', (tester) async {
    final handle = tester.ensureSemantics();
    final a = ScriptedAdapter((o) {
      if (o.path == '/me/step-up') return (201, {'challenge_id': 'ch-1', 'masked_phone': '+84 •••• 678', 'resend_after_s': 60});
      if (o.path == '/me/step-up/ch-1:complete') return (200, {'step_up_token': 'tok-1', 'expires_in': 300});
      return (404, null);
    });
    String? token;
    await pumpHost(
      tester,
      hostScreen(
        Scaffold(
          body: Builder(
            builder: (c) => GestureDetector(
              onTap: () async => token = await showStepUpOtpSheet(c, purpose: 'roles.assign'),
              child: const Text('open'),
            ),
          ),
        ),
        apiOverrides(a),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);

    final field = find.bySemanticsLabel(RegExp('Mã xác thực 6 số'));
    expect(field, findsOneWidget);
    final node = tester.getSemantics(field);
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isTextField, isTrue);
    expect(data.hasAction(SemanticsAction.tap) || data.hasAction(SemanticsAction.focus), isTrue);
    // The boxes are drawn for sighted users only; no duplicate empty nodes.
    expect(node.rect.width, greaterThan(200));

    await tester.enterText(find.byKey(const ValueKey('step-up-otp')), '123456');
    await settle(tester);
    expect((a.hits('POST', '/me/step-up/ch-1:complete').single.data as Map)['otp'], '123456');
    expect(token, 'tok-1');
    await teardownScreen(tester);
    handle.dispose();
  });

  testWidgets('fund hero: the balance has one semantics label, also when hidden', (tester) async {
    final handle = tester.ensureSemantics();
    final a = ScriptedAdapter((o) => (500, null));
    await pumpHost(tester, hostScreen(const WalletScreen(id: 'smashers-q7'), apiOverrides(a, signedIn: false)));
    await settle(tester, frames: 20);

    expect(find.bySemanticsLabel(RegExp(r'^Tổng quỹ đã ghi sổ: [\d.]+ ₫$')), findsOneWidget);
    await tester.tap(find.text('Ẩn'));
    await settle(tester);
    expect(find.bySemanticsLabel('Tổng quỹ đã ghi sổ: đang ẩn'), findsOneWidget);
    await teardownScreen(tester);
    handle.dispose();
  });
}
