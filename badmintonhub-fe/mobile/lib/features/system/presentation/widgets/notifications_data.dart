// Mock inbox (docs/design/CANON.md › Thông báo, hôm nay 19/11). UI-only until the notifications API lands.
import 'package:material_ui/material_ui.dart';

import '../../../../core/ui/ui.dart';
import 'package:badminton_hub/l10n/l10n.dart';

enum NotifCat { all, match, fund, club }

extension NotifCatLabel on NotifCat {
  String label(AppLocalizations l) => switch (this) {
        NotifCat.all => l.commonAll,
        NotifCat.match => l.notificationsCatMatch,
        NotifCat.fund => l.notificationsCatFund,
        NotifCat.club => l.notificationsCatClub,
      };
}

enum NotifAccent { normal, urgent, warn }

class NotifGroup {
  const NotifGroup(this.title, [this.caption]);
  final String title;
  final String? caption;
}

const notifToday = NotifGroup('Hôm nay', 'Thứ Năm · 19/11/2026');
const notifYesterday = NotifGroup('Hôm qua', '18/11');
const notifWeek = NotifGroup('Tuần này');
const notifGroups = [notifToday, notifYesterday, notifWeek];

/// Localized header for the mock groups (the `title` strings above stay as sample data).
String notifGroupTitle(AppLocalizations l, NotifGroup g) => identical(g, notifToday)
    ? l.notificationsGroupToday
    : identical(g, notifYesterday)
        ? l.notificationsGroupYesterday
        : identical(g, notifWeek)
            ? l.notificationsGroupWeek
            : g.title;

class NotifItem {
  const NotifItem({
    required this.id,
    required this.cat,
    required this.group,
    required this.kicker,
    required this.time,
    required this.title,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    this.body,
    this.unread = false,
    this.accent = NotifAccent.normal,
    this.route,
    this.titleWeight = FontWeight.w700,
    this.kickerStrong = false,
    this.chipKicker = false,
    this.iconFilled = true,
    this.titleMoneyCoral = false,
  });
  final String id;
  final NotifCat cat;
  final NotifGroup group;
  final String kicker, time;

  /// `**bold**` segments are rendered strong.
  final String title;
  final String? body;
  final IconData icon;
  final Color iconBg, iconFg;
  final bool unread;
  final NotifAccent accent;

  /// Where tapping the whole card goes (null = stays).
  final String? route;

  /// Prototype `h3` weight per card (font-extrabold / bold / semibold / medium).
  final FontWeight titleWeight;

  /// Kicker in court blue bold (otherwise muted semibold).
  final bool kickerStrong;

  /// Kicker is a pill (card builds it) → 6px gap to the title instead of 4.
  final bool chipKicker;
  final bool iconFilled;

  /// `**…**` in the title renders as coral money (dues reminder).
  final bool titleMoneyCoral;
}

const notificationsMock = <NotifItem>[
  NotifItem(
    id: 'tonight', cat: NotifCat.match, group: notifToday, kicker: 'TỐI NAY 19:30', time: '17:40',
    title: 'Giao lưu thường kỳ Thứ 5 còn 1 slot cuối', body: 'Sân Tân Phong · sân 3 & 4 · Q7 · **65.000 ₫**/người',
    icon: Symbols.sports_rounded, iconBg: AppColors.lime100, iconFg: AppColors.limeText, unread: true, accent: NotifAccent.urgent,
    titleWeight: FontWeight.w800, chipKicker: true,
  ),
  NotifItem(
    id: 'exp-1041', cat: NotifCat.fund, group: notifToday, kicker: 'Thủ quỹ đã duyệt chi', time: '16:52',
    title: 'Lan Ngọc đã duyệt phiếu **#EXP-1041**', body: 'Tiền nước buổi 18/11 · **120.000 ₫**',
    icon: Symbols.receipt_long_rounded, iconBg: AppColors.court100, iconFg: AppColors.court600, unread: true, route: '/clubs/smashers-q7/fund',
    kickerStrong: true,
  ),
  NotifItem(
    id: 'qr', cat: NotifCat.match, group: notifToday, kicker: 'Mã mời buổi 8QXK2M', time: '14:05',
    title: '**Văn Đức** đã đăng ký slot #7 qua QR', body: '3 lượt quét · 1 lượt đăng ký · đóng lúc 18:30',
    icon: Symbols.qr_code_scanner_rounded, iconBg: AppColors.ink100, iconFg: AppColors.ink700, unread: true, route: '/sessions/tonight/invite',
    titleWeight: FontWeight.w500, iconFilled: false,
  ),
  NotifItem(
    id: 'join', cat: NotifCat.club, group: notifToday, kicker: 'YÊU CẦU GIA NHẬP', time: '08:40',
    title: 'Lê Mai Trang xin vào CLB Smashers Q7',
    icon: Symbols.person_add_rounded, iconBg: AppColors.gold100, iconFg: AppColors.goldText, unread: true, chipKicker: true,
  ),
  NotifItem(
    id: 'elo', cat: NotifCat.match, group: notifYesterday, kicker: '+18 Elo', time: '21:15',
    title: 'Thắng 2–1', body: 'Cùng **Minh Quân** thắng **Văn Đức & Hải Nam** · 21–18, 19–21, 21–15 · Sân Thần Sơn',
    icon: Symbols.trending_up_rounded, iconBg: AppColors.ink900, iconFg: AppColors.lime400, route: '/clubs/smashers-q7/leaderboard',
    chipKicker: true, iconFilled: false,
  ),
  NotifItem(
    id: 'mention', cat: NotifCat.club, group: notifYesterday, kicker: 'Bảng tin Smashers Q7', time: '16:40',
    title: '**Bích Phương** đã nhắc đến bạn trong một bài viết',
    icon: Symbols.alternate_email_rounded, iconBg: AppColors.court100, iconFg: AppColors.court600, route: '/posts/bp-smash',
    titleWeight: FontWeight.w600, iconFilled: false,
  ),
  NotifItem(
    id: 'dues', cat: NotifCat.fund, group: notifWeek, kicker: 'NHẮC ĐÓNG QUỸ', time: 'Thứ Ba',
    title: 'Quỹ tháng 11 · **150.000 ₫**', body: 'Hạn chót 25/11. Chuyển khoản vào VietinBank •••• 8012 (CLB SMASHERS Q7), app tự đối soát.',
    icon: Symbols.payments_rounded, iconBg: AppColors.coral100, iconFg: AppColors.coral600, accent: NotifAccent.warn,
    titleWeight: FontWeight.w800, chipKicker: true, titleMoneyCoral: true,
  ),
  NotifItem(
    id: 'invite', cat: NotifCat.club, group: notifWeek, kicker: 'Lời mời vào CLB', time: '18/11',
    title: 'Khánh Linh mời bạn vào CLB Smash Đêm Bình Thạnh', body: '15 thành viên · CLB cộng đồng ở Bình Thạnh',
    icon: Symbols.groups_2_rounded, iconBg: AppColors.ink100, iconFg: AppColors.court600, iconFilled: false,
  ),
];

/// Parses `**bold**` markup into spans.
/// A bold segment starting with `#` (e.g. `**#EXP-1041**`) uses [link] when given.
List<TextSpan> richSpans(String s, TextStyle bold, {TextStyle? link}) {
  final parts = s.split('**');
  return [
    for (var i = 0; i < parts.length; i++) TextSpan(text: parts[i], style: i.isOdd ? (link != null && parts[i].startsWith('#') ? link : bold) : null),
  ];
}
