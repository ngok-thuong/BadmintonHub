// "Tất toán buổi" on the session detail (F05 UC-05-10, F08 ledger): for members with `session.settle` once the
// session is finished. Preview numbers come from GET /sessions/{id}/settlement/preview (already on the screen);
// confirm → OTP step-up `session.settle` → POST /sessions/{id}/settle (Idempotency-Key) → result sheet.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../club/data/club_providers.dart' show clubDetailProvider;
import '../../../sessions/data/session_models.dart' show SettlementPreview;
import '../../data/fund_api.dart' show newFundKey;
import '../../data/fund_models.dart';
import '../../data/fund_providers.dart';
import 'fund_common.dart';

class SessionSettleCard extends ConsumerStatefulWidget {
  const SessionSettleCard({
    super.key,
    required this.sessionId,
    required this.clubId,
    required this.status,
    required this.version,
    required this.preview,
    required this.onSettled,
  });
  final String sessionId, clubId, status;
  final int version;
  final SettlementPreview? preview;

  /// Re-read the session + cost card after a settlement.
  final VoidCallback onSettled;

  /// Shown only for finished / settled sessions of clubs where I hold `session.settle`.
  static bool visible(WidgetRef ref, {required String? clubId, required String status, required bool mock}) {
    if (mock || clubId == null || (status != 'finished' && status != 'settled')) return false;
    return ref.watch(clubDetailProvider(clubId)).value?.can('session.settle') ?? false;
  }

  @override
  ConsumerState<SessionSettleCard> createState() => _SessionSettleCardState();
}

class _SessionSettleCardState extends ConsumerState<SessionSettleCard> {
  final _key = newFundKey();
  bool _busy = false;

  Future<void> _settle() async {
    final l = context.l10n;
    final p = widget.preview;
    final ok = await showRallySheet<bool>(
      context,
      title: l.fundSettleConfirmTitle,
      subtitle: l.fundSettleConfirmBody,
      child: Builder(
        builder: (ctx) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (p != null) ..._numbers(ctx.l10n, p),
            const SizedBox(height: 16),
            RallyButton(
              key: const Key('settle_confirm'),
              label: ctx.l10n.fundSettleConfirm,
              icon: Symbols.task_alt_rounded,
              expand: true,
              onPressed: () => Navigator.pop(ctx, true),
            ),
            const SizedBox(height: 8),
            RallyButton(label: ctx.l10n.commonCancel, variant: ButtonVariant.ghost, expand: true, onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final r = await fundStepUp(
      context,
      clubId: widget.clubId,
      subtitle: l.fundSettleStepUp,
      action: (t) =>
          ref.read(fundActionsProvider).settleSession(widget.clubId, widget.sessionId, version: widget.version, stepUpToken: t, idempotencyKey: _key),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (r == null) return;
    widget.onSettled();
    await _showResult(r);
  }

  List<Widget> _numbers(AppLocalizations l, SettlementPreview p) => [
    FundKv(l.sessionDetailTotalCost, Text(fmtMoney(p.total), style: AppText.num(14)), divider: false),
    if (p.subsidy > 0) FundKv(l.sessionDetailClubSubsidy, Text('−${fmtMoney(p.subsidy)}', style: AppText.num(14))),
    FundKv(l.fundSettlePerHead(p.chargeableCount), Text(fmtMoney(p.perHead), style: AppText.num(14, color: AppColors.court600))),
  ];

  Future<void> _showResult(Settlement r) => showRallySheet<void>(
    context,
    title: context.l10n.fundSettleDoneTitle,
    subtitle: context.l10n.fundSettleDoneBody(r.chargeableCount, fmtMoney(r.perHead)),
    child: Builder(
      builder: (ctx) {
        final l = ctx.l10n;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FundKv(l.sessionDetailTotalCost, Text(fmtMoney(r.total), style: AppText.num(14)), divider: false),
            if (r.subsidy > 0) FundKv(l.sessionDetailClubSubsidy, Text(fmtMoney(r.subsidy), style: AppText.num(14))),
            FundKv(l.fundSettleCollected, Text(fmtMoney(r.collected), style: AppText.num(14, color: AppColors.court600))),
            FundKv(l.fundSettleCharges, Text('${r.charges.length}', style: AppText.num(14))),
            if (r.paidFromCreditCount > 0) FundKv(l.fundSettlePaidFromCredit, Text('${r.paidFromCreditCount}', style: AppText.num(14))),
            const SizedBox(height: 16),
            RallyButton(label: l.commonDone, expand: true, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final settled = widget.status == 'settled';
    return RallyCard(
      key: const Key('session_settle'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: l.fundSettleTitle,
            icon: Symbols.receipt_long_rounded,
            trailing: settled ? RallyChip(label: l.fundSettled, icon: Symbols.task_alt_rounded, tone: ChipTone.limeSoft) : null,
          ),
          Text(settled ? l.fundSettledBody : l.fundSettleBody, style: AppText.small.copyWith(height: 1.45)),
          if (!settled) ...[
            if (widget.preview != null) ...[const SizedBox(height: 8), ..._numbers(l, widget.preview!)],
            const SizedBox(height: 12),
            RallyButton(
              key: const Key('session_settle_btn'),
              label: l.fundSettle,
              icon: Symbols.task_alt_rounded,
              variant: ButtonVariant.ink,
              expand: true,
              loading: _busy,
              onPressed: _busy ? null : _settle,
            ),
          ],
        ],
      ),
    );
  }
}
