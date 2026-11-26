// Vietnamese kicker + icon per notification `type` (F11 §8.1 catalogue, badmintonhub-be
// app/services/notifications/templates.py). Unknown types fall back to their category, then to "Hệ thống".
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';

/// How a notification card looks: the kicker above the title and the icon tile.
typedef NotifLook = ({String kicker, IconData icon, Color bg, Color fg});

const _court = (AppColors.court100, AppColors.court600);
const _lime = (AppColors.lime100, AppColors.limeText);
const _gold = (AppColors.gold100, AppColors.goldText);
const _coral = (AppColors.coral100, AppColors.coral600);
const _ink = (AppColors.ink100, AppColors.ink700);
const _dark = (AppColors.ink900, AppColors.lime400);

/// Every type the backend emits today, mapped to (kicker, icon, colours).
NotifLook? _byType(AppLocalizations l, String type) {
  final (String, IconData, (Color, Color))? x = switch (type) {
    // F01 system
    'security_new_login' || 'security_logout_all' => (l.notifKindSecurity, Symbols.shield_lock_rounded, _coral),
    // F03 club
    'join_request' => (l.notifKindJoinRequest, Symbols.person_add_rounded, _gold),
    'join_request_approved' || 'join_request_rejected' => (l.notifKindJoinResult, Symbols.how_to_reg_rounded, _gold),
    'club_invitation' || 'club_invitation_accepted' => (l.notifKindClubInvite, Symbols.mail_rounded, _gold),
    'member_left' || 'member_removed' => (l.notifKindMembers, Symbols.group_remove_rounded, _ink),
    'role_granted' => (l.notifKindRole, Symbols.badge_rounded, _court),
    // F05 session
    'session_created' => (l.notifKindSessionNew, Symbols.event_available_rounded, _lime),
    'session_last_slot' => (l.notifKindLastSlot, Symbols.local_fire_department_rounded, _coral),
    'session_updated' => (l.notifKindSessionChanged, Symbols.edit_calendar_rounded, _court),
    'session_cancelled' => (l.notifKindSessionCancelled, Symbols.event_busy_rounded, _coral),
    'session_reminder' => (l.notifKindReminder, Symbols.alarm_rounded, _lime),
    'guest_registration_pending' => (l.notifKindGuestPending, Symbols.person_search_rounded, _gold),
    'guest_registration_approved' => (l.notifKindGuestApproved, Symbols.how_to_reg_rounded, _lime),
    'guest_registration_rejected' => (l.notifKindGuestRejected, Symbols.person_off_rounded, _ink),
    'waitlist_promoted' => (l.notifKindWaitlist, Symbols.confirmation_number_rounded, _lime),
    'registration_via_invite' => (l.notifKindInviteCode, Symbols.qr_code_scanner_rounded, _ink),
    // F06 match
    'match_scheduled' => (l.notifKindPairing, Symbols.sports_tennis_rounded, _lime),
    'match_confirm_request' => (l.notifKindConfirmScore, Symbols.fact_check_rounded, _court),
    'match_disputed' => (l.notifKindDispute, Symbols.report_rounded, _coral),
    'match_voided' => (l.notifKindVoided, Symbols.block_rounded, _ink),
    'match_rating_updated' || 'elo_adjusted' => (l.notifKindElo, Symbols.trending_up_rounded, _dark),
    'tier_promoted' || 'tier_demoted' => (l.notifKindTier, Symbols.military_tech_rounded, _dark),
    // F08 fund
    'dues_charged' => (l.notifKindDues, Symbols.payments_rounded, _court),
    'dues_reminder' => (l.notifKindDebt, Symbols.payments_rounded, _coral),
    'session_fee_charged' => (l.notifKindSessionFee, Symbols.receipt_rounded, _court),
    'topup_received' || 'topup_mismatch' => (l.notifKindTopup, Symbols.south_west_rounded, _court),
    'bank_txn_unmatched' => (l.notifKindUnmatched, Symbols.account_balance_rounded, _gold),
    'expense_approval_request' || 'expense_approved' || 'expense_rejected' || 'expense_paid' => (l.notifKindExpense, Symbols.receipt_long_rounded, _court),
    'member_restricted' => (l.notifKindRestricted, Symbols.lock_rounded, _coral),
    'grace_granted' => (l.notifKindGrace, Symbols.schedule_rounded, _gold),
    'charge_waived' => (l.notifKindWaiver, Symbols.money_off_rounded, _lime),
    'refund_issued' => (l.notifKindRefund, Symbols.undo_rounded, _court),
    _ => null,
  };
  if (x == null) return null;
  return (kicker: x.$1, icon: x.$2, bg: x.$3.$1, fg: x.$3.$2);
}

NotifLook _byCategory(AppLocalizations l, String category) {
  final (String, IconData, (Color, Color)) x = switch (category) {
    'session' => (l.notifCatSession, Symbols.sports_rounded, _lime),
    'match' => (l.notifCatMatch, Symbols.emoji_events_rounded, _lime),
    'fund' => (l.notifCatFund, Symbols.payments_rounded, _court),
    'club' => (l.notifCatClub, Symbols.groups_2_rounded, (AppColors.ink100, AppColors.court600)),
    'social' => (l.notifCatSocial, Symbols.alternate_email_rounded, _court),
    _ => (l.notifCatSystem, Symbols.shield_rounded, _ink),
  };
  return (kicker: x.$1, icon: x.$2, bg: x.$3.$1, fg: x.$3.$2);
}

/// Kicker + icon for a notification: its `type` first, then its `category`, then "Hệ thống".
NotifLook notifLook(AppLocalizations l, {required String type, required String category}) => _byType(l, type) ?? _byCategory(l, category);

/// Whether [type] has its own entry (tests use it to check the catalogue is covered).
bool notifTypeKnown(AppLocalizations l, String type) => _byType(l, type) != null;
