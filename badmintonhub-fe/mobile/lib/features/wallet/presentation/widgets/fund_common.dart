// Shared bits for the API-backed fund screens: loading / error states, error toast, step-up wrapper and the
// Vietnamese labels for backend enums (categories, entry kinds, ledger accounts, expense statuses, reasons).
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/mock/canon.dart' show ClubRoleLabel;
import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../auth/data/auth_models.dart' show ApiException;
import '../../../club/data/club_models.dart' show clubRoleOf;
import '../../../club/presentation/widgets/step_up_sheet.dart';
import '../../data/fund_errors.dart';
import 'wallet_bits.dart';

void showFundError(BuildContext context, Object e) => showRallyToast(context, fundErrorText(context.l10n, e), icon: Symbols.error_rounded);

/// Runs a sensitive call with the step-up OTP flow (403 STEP_UP_REQUIRED → OTP sheet → retry with the token).
/// Returns null when the user closed the sheet or the call failed (the failure is shown as a toast).
Future<T?> fundStepUp<T>(BuildContext context, {required Future<T> Function(String? token) action, String? clubId, String? subtitle}) async {
  try {
    return await runWithStepUp<T>(context, action: action, clubId: clubId, subtitle: subtitle);
  } on ApiException catch (e) {
    if (context.mounted) showFundError(context, e);
    return null;
  }
}

class FundLoading extends StatelessWidget {
  const FundLoading({super.key, this.cards = 2, this.hero = true});
  final int cards;
  final bool hero;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.fundLoading,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hero) ...[const Skeleton(height: 220, radius: AppRadius.card), const SizedBox(height: 16)],
        for (var i = 0; i < cards; i++) ...[
          RallyCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Skeleton(width: 120, height: 12),
                const SizedBox(height: 10),
                const Skeleton(height: 18),
                const SizedBox(height: 8),
                Skeleton(width: i.isEven ? 200 : 160, height: 12),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}

class FundErrorCard extends StatelessWidget {
  const FundErrorCard({super.key, required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final network = error is ApiException && (error as ApiException).code == 'NETWORK';
    return RallyCard(
      key: const Key('fund_error'),
      child: RallyStateView(
        icon: network ? Symbols.cloud_off_rounded : Symbols.error_rounded,
        tint: network ? AppColors.ink100 : AppColors.coral100,
        iconColor: network ? AppColors.ink700 : AppColors.coral600,
        title: context.l10n.fundLoadErrorTitle,
        message: fundErrorText(context.l10n, error),
        primaryLabel: context.l10n.commonRetry,
        onPrimary: onRetry,
      ),
    );
  }
}

/// Key/value line used in the fund sheets (`.kv` rows with a top hairline).
class FundKv extends StatelessWidget {
  const FundKv(this.label, this.value, {super.key, this.divider = true});
  final String label;
  final Widget value;
  final bool divider;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 10),
    decoration: BoxDecoration(
      border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: AppText.body.copyWith(fontSize: 13, color: AppColors.muted)),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Align(alignment: Alignment.centerRight, child: value),
        ),
      ],
    ),
  );
}

String fundCategoryLabel(AppLocalizations l, String c) => switch (c) {
  'court' => l.expenseCreateCatCourt,
  'shuttle' => l.expenseCreateCatShuttle,
  'water' => l.expenseCreateCatWater,
  _ => l.commonOther,
};

IconData fundCategoryIcon(String c) => switch (c) {
  'court' => Symbols.stadium_rounded,
  'shuttle' => Symbols.sports_tennis_rounded,
  'water' => Symbols.water_full_rounded,
  _ => Symbols.more_horiz_rounded,
};

/// Expense-mix colours (same as the prototype donut).
int fundCategoryColor(String c) => switch (c) {
  'court' => 0xFF1E5BFF,
  'shuttle' => 0xFF0B1026,
  'water' => 0xFFB8E62E,
  _ => 0xFFFFC83D,
};

String fundEntryKindLabel(AppLocalizations l, String kind) => switch (kind) {
  'opening_balance' => l.fundKindOpening,
  'topup' => l.fundKindTopup,
  'dues_charge' => l.fundKindDues,
  'session_charge' => l.fundKindSession,
  'expense_payout' => l.fundKindExpense,
  'refund' => l.fundKindRefund,
  'waiver' => l.fundKindWaiver,
  'credit_apply' => l.fundKindCreditApply,
  'guarantee_transfer' => l.fundKindGuarantee,
  'write_off' => l.fundKindWriteOff,
  'reversal' => l.fundKindReversal,
  _ => l.fundKindAdjust,
};

String fundAccountLabel(AppLocalizations l, String type) => switch (type) {
  'bank' => l.fundAccBank,
  'member_receivable' => l.fundAccReceivable,
  'member_credit' => l.fundAccCredit,
  'income_dues' => l.fundAccIncomeDues,
  'income_session' => l.fundAccIncomeSession,
  'income_other' => l.fundAccIncomeOther,
  'subsidy' => l.fundAccSubsidy,
  'expense' => l.fundAccExpense,
  'equity' => l.fundAccEquity,
  _ => l.fundAccOther,
};

const rejectReasonCodes = ['missing_receipt', 'amount_mismatch', 'not_agreed', 'other'];

String fundRejectReasonLabel(AppLocalizations l, String? code) => switch (code) {
  'missing_receipt' => l.fundRejectMissingReceipt,
  'amount_mismatch' => l.fundRejectAmountMismatch,
  'not_agreed' => l.fundRejectNotAgreed,
  _ => l.commonOther,
};

/// `chairman` → "Chủ nhiệm" (CLB role labels from the canon).
String fundRoleLabel(String role) => clubRoleOf(role).label;

/// DESIGN-SYSTEM §9 "Trạng thái phiếu chi".
Widget expenseStatusChip(AppLocalizations l, String status) => switch (status) {
  'pending' => MiniChip(label: l.commonPendingApproval, tone: ChipTone.gold),
  'approved' => MiniChip(label: l.approvalsTabApproved, tone: ChipTone.limeSoft),
  'paid' => MiniChip(label: l.fundExpensePaid, icon: Symbols.attach_file_rounded, tone: ChipTone.limeSoft),
  'rejected' => MiniChip(label: l.fundExpenseRejected, tone: ChipTone.coral),
  'cancelled' => MiniChip(label: l.fundExpenseCancelled),
  _ => MiniChip(label: l.fundExpenseDraft),
};

/// "09:12 hôm nay" / "09:12 · 18/11".
String fundWhen(AppLocalizations l, DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = t.year == n.year && t.month == n.month && t.day == n.day;
  return today ? l.fundTimeToday(fmtTime(t)) : '${fmtTime(t)} · ${fmtDate(t)}';
}

/// Initials for a name ("Lan Ngọc" → "LN").
String fundInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts[parts.length - 2].characters.first + parts.last.characters.first).toUpperCase();
}

/// Stable avatar tint from an id.
int fundTint(String id) => id.codeUnits.fold(0, (a, b) => a + b) % 6;
