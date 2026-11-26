// T-5: a ledger line from a bank-webhook top-up carries only the transfer memo as its title; the app shows
// "Nạp quỹ · <memo>" like the seeded lines. Also: the amount keypad shows no CANON figures unless asked.
import 'package:badminton_hub/features/wallet/data/fund_models.dart';
import 'package:badminton_hub/features/wallet/presentation/wallet_screen.dart';
import 'package:badminton_hub/features/wallet/presentation/widgets/amount_keypad.dart';
import 'package:badminton_hub/features/wallet/presentation/widgets/fund_tx.dart';
import 'package:badminton_hub/l10n/app_localizations_vi.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../sessions/harness.dart';
import 'fund_fixtures.dart';

LedgerRow row(String kind, String title) => LedgerRow.fromJson({...ledgerRowJson(kind: kind, title: title), 'ref_type': 'bank_transaction'});

void main() {
  final l = AppLocalizationsVi();

  test('webhook top-up (memo only) reads "Nạp quỹ · memo"; seeded and other lines are unchanged', () {
    expect(ledgerRowTitle(l, row('topup', 'SMQ7 8QXK2M')), 'Nạp quỹ · SMQ7 8QXK2M');
    expect(ledgerRowTitle(l, row('topup', 'Nạp quỹ · SMQ7 8QXK2M')), 'Nạp quỹ · SMQ7 8QXK2M');
    expect(ledgerRowTitle(l, row('topup', 'Thu Hà nạp quỹ')), 'Thu Hà nạp quỹ');
    expect(ledgerRowTitle(l, row('expense_payout', 'Tiền nước buổi 18/11')), 'Tiền nước buổi 18/11');
    // No memo: the server falls back to the raw kind.
    expect(ledgerRowTitle(l, row('topup', 'topup')), 'Nạp quỹ');
    expect(ledgerRowTitle(l, row('opening_balance', '')), 'Số dư đầu kỳ');
    final tx = txFromRow(l, row('topup', 'SMQ7 8QXK2M'));
    expect(tx.title, 'Nạp quỹ · SMQ7 8QXK2M');
    expect(tx.sheetTitle, 'Nạp quỹ · SMQ7 8QXK2M');
  });

  testWidgets('Quỹ CLB ledger shows the webhook top-up as "Nạp quỹ · SMQ7 …"', (tester) async {
    final a = ScriptedAdapter((o) {
      if (o.path == '/clubs/$clubId/fund') return (200, overviewJson());
      if (o.path == '/funds/$fundId/summary') return (200, summaryJson());
      if (o.path == '/funds/$fundId/ledger') return (200, page([ledgerRowJson(title: 'SMQ7 8QXK2M')]));
      return (404, null);
    });
    await pumpHost(tester, hostScreen(const WalletScreen(id: clubId), apiOverrides(a)));
    await settle(tester, frames: 20);
    await tester.scrollUntilVisible(find.text('Nạp quỹ · SMQ7 8QXK2M'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Nạp quỹ · SMQ7 8QXK2M'), findsOneWidget);
    expect(find.text('SMQ7 8QXK2M'), findsNothing);
    await teardownScreen(tester);
  });

  testWidgets('amount keypad: no sample balance / approver unless the caller passes them', (tester) async {
    await pumpHost(tester, hostScreen(Scaffold(body: AmountKeypad(initial: 50000, showDone: false, onChanged: (_) {})), const []));
    await tester.pump();
    expect(find.textContaining('4.210.000'), findsNothing);
    expect(find.textContaining('Lan Ngọc'), findsNothing);
    expect(find.text('Xong'), findsNothing);
    await teardownScreen(tester);

    await pumpHost(
      tester,
      hostScreen(
        Scaffold(
          body: AmountKeypad(initial: 0, available: 1200000, dualThreshold: 2000000, approverName: 'Thủ Quỹ', onChanged: (_) {}),
        ),
        const [],
      ),
    );
    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.textContaining('1.200.000'), findsOneWidget);
    expect(find.textContaining('Thủ Quỹ'), findsOneWidget);
    expect(find.text('Xong'), findsOneWidget);
    await teardownScreen(tester);
  });
}
