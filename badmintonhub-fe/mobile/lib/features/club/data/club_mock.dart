// Feature mock data for CLB screens — mirrors docs/design/CANON.md ("CLB của tôi", "Mã mời")
// and prototype/pages/club/*.html. Screens read it through the providers at the bottom.
import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/tokens.dart';

/// Monogram colours (`.mono` swatches in the prototype). `bg2` = gradient end.
class MonoPalette {
  const MonoPalette(this.bg, this.fg, [this.bg2]);
  final Color bg;
  final Color fg;
  final Color? bg2;
}

abstract final class MonoPalettes {
  static const lime = MonoPalette(AppColors.lime400, AppColors.ink900);
  static const court = MonoPalette(AppColors.court600, Color(0xFFFFFFFF));
  static const gold = MonoPalette(AppColors.gold400, AppColors.ink900, Color(0xFFFF9F43));
  static const coral = MonoPalette(AppColors.coral500, Color(0xFFFFFFFF));
  static const violet = MonoPalette(Color(0xFF5B3FD1), Color(0xFFFFFFFF));
  static const teal = MonoPalette(Color(0xFF0E8C6B), Color(0xFFFFFFFF));
  static const ink = MonoPalette(AppColors.ink900, Color(0xFFFFFFFF));
  static const night = MonoPalette(AppColors.ink700, AppColors.lime400, AppColors.ink900);
  static const coralSoft = MonoPalette(AppColors.coral100, AppColors.coral600);

  /// Swatches offered on "Tạo CLB" (order = prototype).
  static const swatches = [lime, court, gold, coral, violet, teal];
  static const swatchNames = ['Lime', 'Xanh court', 'Vàng', 'San hô', 'Tím', 'Xanh ngọc'];
}

/// Invite-code alphabet (CANON): 32 chars, no 0/O/1/I.
const clubCodeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

enum JoinMode { open, approve, invite }

extension JoinModeLabel on JoinMode {
  String get label => switch (this) { JoinMode.open => 'Mở', JoinMode.approve => 'Duyệt', JoinMode.invite => 'Chỉ mời' };
}

/// Monogram for the clubs in `myClubsProvider`.
const clubMonos = <String, (String, MonoPalette)>{
  'smashers-q7': ('SQ7', MonoPalettes.lime),
  'pmh': ('PMH', MonoPalettes.gold),
  'it-sg': ('IT', MonoPalettes.ink),
};

class MyPendingRequest {
  const MyPendingRequest({required this.id, required this.name, required this.mono, required this.palette, required this.members, required this.place, required this.sentAt, required this.expiresAt, this.clubId});
  final String id, name, mono, place, sentAt, expiresAt;
  final MonoPalette palette;
  final int members;

  /// API only: the club the request was sent to.
  final String? clubId;
}

class MyInvitation {
  const MyInvitation({required this.id, required this.fromName, required this.fromInitials, required this.fromTint, required this.date, required this.name, required this.mono, required this.palette, required this.members, required this.area, required this.quote});
  final String id, fromName, fromInitials, date, name, mono, area, quote;
  final int fromTint, members;
  final MonoPalette palette;
}

class DiscoverClub {
  const DiscoverClub({required this.name, required this.mono, required this.palette, required this.members, required this.mode, required this.elo, required this.km, required this.where, required this.schedule, required this.tags, required this.code, this.pending = false, this.extra});
  final String name, mono, where, schedule, code;
  final MonoPalette palette;
  final int members, elo;
  final JoinMode mode;
  final double km;
  final List<String> tags; // sang · toi · cuoituan
  final bool pending;
  final String? extra;

  /// Độ khớp theo Elo của bạn (prototype: 100 − |Δ| × 0,25).
  int matchFor(int myElo) => (100 - (elo - myElo).abs() * .25).clamp(0, 100).round();
}

enum JoinPostKind { pin, video, find, qa }

class JoinPost {
  const JoinPost(this.kind, this.title, this.who);
  final JoinPostKind kind;
  final String title, who;
}

class JoinClubInfo {
  const JoinClubInfo({
    required this.code,
    required this.name,
    required this.mono,
    required this.palette,
    required this.mode,
    required this.since,
    required this.tagline,
    required this.members,
    required this.elo,
    required this.rank,
    required this.fee,
    required this.days,
    required this.venue,
    required this.address,
    required this.ownerInitials,
    required this.ownerName,
    required this.ownerElo,
    required this.ownerTint,
    required this.expiry,
    required this.posts,
    this.ownerIsMe = false,
    this.pendingSince,
    this.clubId,
    this.isMember = false,
    this.questions = const [],
    this.myRoleLabel,
    this.myRating,
  });
  final String code, name, mono, since, tagline, rank, venue, address, ownerInitials, ownerName, ownerElo, expiry;
  final MonoPalette palette;
  final JoinMode mode;
  final int members, elo, fee, ownerTint;
  final Map<String, String> days; // T3 → 19:30
  final List<JoinPost> posts;
  final bool ownerIsMe;
  final String? pendingSince;

  /// API only: club behind the code, whether I'm already in it, the club's join questions.
  final String? clubId;
  final bool isMember;
  final List<String> questions;
  final String? myRoleLabel;
  final int? myRating;
}

class ClubInviteInfo {
  const ClubInviteInfo({required this.id, required this.name, required this.mono, required this.palette, required this.code, required this.mode, required this.uses, required this.pending, required this.pendingWho});
  final String id, name, mono, code, pendingWho;
  final MonoPalette palette;
  final JoinMode mode;
  final int uses, pending;
}

class ClubJoinRequest {
  const ClubJoinRequest({required this.player, required this.sentLine, required this.message});
  final Player player;
  final String sentLine, message;
}

abstract final class ClubMock {
  /// Khách xem trang đích (CANON): Phúc An · Elo 1.385 · Vàng II.
  static const guestName = 'Phúc An';
  static const guestElo = 1385;

  static const pending = [
    MyPendingRequest(id: 'rmw', name: 'CLB Rạch Miễu Weekend', mono: 'RMW', palette: MonoPalettes.violet, members: 36, place: 'NTĐ Rạch Miễu, Phú Nhuận', sentAt: '17/11/2026', expiresAt: '01/12/2026'),
  ];

  static const invitations = [
    MyInvitation(
      id: 'sd-bt', fromName: 'Khánh Linh', fromInitials: 'KL', fromTint: 4, date: '18/11', name: 'Smash Đêm Bình Thạnh', mono: 'SĐ', palette: MonoPalettes.night, members: 15, area: 'Bình Thạnh',
      quote: '“Anh Kiệt qua đánh với nhóm tối nhé, tụi em đang thiếu người trình Vàng.”',
    ),
  ];

  static const discover = [
    DiscoverClub(name: 'CLB Rạch Miễu Weekend', mono: 'RMW', palette: MonoPalettes.violet, members: 36, mode: JoinMode.approve, elo: 1450, km: 7.1, where: 'NTĐ Rạch Miễu, Phú Nhuận', schedule: 'T7 · CN 07:00', tags: ['sang', 'cuoituan'], code: 'RMWKND', pending: true),
    DiscoverClub(name: 'Badminton Thủ Đức Club', mono: 'TĐC', palette: MonoPalettes.teal, members: 42, mode: JoinMode.open, elo: 1380, km: 12.5, where: 'Thủ Đức', schedule: 'T3 · T5 19:00 · CN 07:00', tags: ['toi', 'sang', 'cuoituan'], code: 'TDCLUB'),
    DiscoverClub(name: 'Kèo Trưa Văn Phòng Q1', mono: 'VP', palette: MonoPalettes.court, members: 28, mode: JoinMode.open, elo: 1350, km: 5.6, where: 'Quận 1', schedule: 'T2 – T6 12:00', tags: [], code: 'VPTRUA'),
    DiscoverClub(name: 'Cầu Lông Nữ Q3', mono: 'NQ3', palette: MonoPalettes.coralSoft, members: 20, mode: JoinMode.approve, elo: 1290, km: 4.8, where: 'Quận 3', schedule: 'T2 · T4 18:00', tags: ['toi'], code: 'NUQ3HK', extra: 'CLB nữ'),
  ];

  static const join = <String, JoinClubInfo>{
    'Q7SMSH': JoinClubInfo(
      code: 'Q7SMSH', name: 'CLB Smashers Q7', mono: 'SQ7', palette: MonoPalettes.lime, mode: JoinMode.approve, since: '03/2024', tagline: 'Giao lưu đôi 4 buổi/tuần, chia cặp theo Elo',
      members: 24, elo: 1398, rank: 'Vàng II', fee: 150000, days: {'T3': '19:30', 'T5': '19:30', 'T7': '19:30', 'CN': '08:00'}, venue: 'Sân Cầu Lông Tân Phong', address: '12 Nguyễn Thị Thập, Q7',
      ownerInitials: 'MH', ownerName: 'Minh Hoàng', ownerElo: '1.612 · Bạch Kim II', ownerTint: 0, expiry: 'Mã hết hạn 26/11/2026',
      posts: [
        JoinPost(JoinPostKind.pin, 'Giải nội bộ tháng 12: đăng ký trước 30/11', 'Minh Hoàng · 👍 🔥 🏸 18 · 9 bình luận'),
        JoinPost(JoinPostKind.video, 'Pha smash 9 giây · trận 18/11', 'Bích Phương · 24 lượt thích · 6 bình luận'),
        JoinPost(JoinPostKind.find, 'Tối nay còn 1 slot, 19:30 sân 3 & 4', 'Minh Hoàng · 65.000 ₫/người'),
      ],
    ),
    'PMH6AM': JoinClubInfo(
      code: 'PMH6AM', name: 'Cầu Lông Sáng Phú Mỹ Hưng', mono: 'PMH', palette: MonoPalettes.gold, mode: JoinMode.approve, since: '10/2026', tagline: 'Đánh sáng sớm trước giờ làm, 3 buổi/tuần',
      members: 12, elo: 1360, rank: 'Vàng III', fee: 150000, days: {'T2': '06:00', 'T4': '06:00', 'T6': '06:00'}, venue: 'Sân Kỳ Hòa', address: '824 Sư Vạn Hạnh, Q10',
      ownerInitials: 'TK', ownerName: 'Tuấn Kiệt', ownerElo: '1.420 · Vàng II', ownerTint: 0, ownerIsMe: true, expiry: 'Mã hết hạn 26/11/2026',
      posts: [
        JoinPost(JoinPostKind.pin, 'Lịch cố định T2 · T4 · T6 lúc 06:00 tại Kỳ Hòa', 'Tuấn Kiệt · 👍 🔥 9'),
        JoinPost(JoinPostKind.find, 'Sáng thứ 6 thiếu 1 người đánh đôi', 'Tuấn Kiệt · 3 bình luận'),
        JoinPost(JoinPostKind.qa, 'Nên dùng cầu gì cho sân Kỳ Hòa?', 'Thành viên · 5 bình luận'),
      ],
    ),
    'TDCLUB': JoinClubInfo(
      code: 'TDCLUB', name: 'Badminton Thủ Đức Club', mono: 'TĐC', palette: MonoPalettes.teal, mode: JoinMode.open, since: '06/2023', tagline: 'CLB mở, chào đón mọi trình độ',
      members: 42, elo: 1380, rank: 'Vàng II', fee: 120000, days: {'T3': '19:00', 'T5': '19:00', 'CN': '07:00'}, venue: 'Nhà thi đấu Thủ Đức', address: 'TP. Thủ Đức',
      ownerInitials: 'GB', ownerName: 'Gia Bảo', ownerElo: '1.502 · Bạch Kim III', ownerTint: 5, expiry: 'Mã không hết hạn',
      posts: [
        JoinPost(JoinPostKind.pin, 'Chào mừng thành viên mới tháng 11!', 'Gia Bảo · 👍 🔥 31'),
        JoinPost(JoinPostKind.video, 'Highlight giải giao hữu CN 16/11', 'Gia Bảo · 40 lượt thích'),
        JoinPost(JoinPostKind.find, 'T5 tuần này mở thêm 2 sân', 'Gia Bảo · 12 bình luận'),
      ],
    ),
    'VPTRUA': JoinClubInfo(
      code: 'VPTRUA', name: 'Kèo Trưa Văn Phòng Q1', mono: 'VP', palette: MonoPalettes.court, mode: JoinMode.open, since: '01/2025', tagline: 'Đánh nhanh 60 phút giờ nghỉ trưa',
      members: 28, elo: 1350, rank: 'Vàng III', fee: 100000, days: {'T2': '12:00', 'T3': '12:00', 'T4': '12:00', 'T5': '12:00', 'T6': '12:00'}, venue: 'Sân gần Quận 1', address: 'Quận 1, TP.HCM',
      ownerInitials: 'PA', ownerName: 'Phúc An', ownerElo: '1.410 · Vàng II', ownerTint: 3, expiry: 'Mã hết hạn 26/11/2026',
      posts: [
        JoinPost(JoinPostKind.find, 'Trưa nay còn 2 slot', 'Phúc An · 4 bình luận'),
        JoinPost(JoinPostKind.pin, 'Quy định: đến muộn quá 10 phút nhường slot', 'Phúc An · 👍 15'),
        JoinPost(JoinPostKind.qa, 'Có chỗ để xe máy không?', 'Thành viên · 7 bình luận'),
      ],
    ),
    'NUQ3HK': JoinClubInfo(
      code: 'NUQ3HK', name: 'Cầu Lông Nữ Q3', mono: 'NQ3', palette: MonoPalettes.coralSoft, mode: JoinMode.approve, since: '08/2025', tagline: 'CLB dành cho nữ, tập kỹ thuật và giao lưu',
      members: 20, elo: 1290, rank: 'Bạc I', fee: 150000, days: {'T2': '18:00', 'T4': '18:00'}, venue: 'Sân gần Quận 3', address: 'Quận 3, TP.HCM',
      ownerInitials: 'TH', ownerName: 'Thu Hà', ownerElo: '1.388 · Vàng II', ownerTint: 2, expiry: 'Mã hết hạn 26/11/2026',
      posts: [
        JoinPost(JoinPostKind.pin, 'Buổi tập kỹ thuật cầu lốp T4', 'Thu Hà · 👍 🔥 12'),
        JoinPost(JoinPostKind.video, 'Pha cứu cầu đẹp nhất tuần', 'Thu Hà · 22 lượt thích'),
        JoinPost(JoinPostKind.qa, 'Mới chơi có vào được không?', 'Thành viên · 9 bình luận'),
      ],
    ),
    'RMWKND': JoinClubInfo(
      code: 'RMWKND', name: 'CLB Rạch Miễu Weekend', mono: 'RMW', palette: MonoPalettes.violet, mode: JoinMode.approve, since: '04/2024', tagline: 'Đánh sáng cuối tuần, 10 sân rộng rãi',
      members: 36, elo: 1450, rank: 'Vàng I', fee: 200000, days: {'T7': '07:00', 'CN': '07:00'}, venue: 'Nhà thi đấu Rạch Miễu', address: '1 Hoa Phượng, Phú Nhuận',
      ownerInitials: 'ĐT', ownerName: 'Đức Thịnh', ownerElo: '1.530 · Bạch Kim III', ownerTint: 4, expiry: 'Mã hết hạn 26/11/2026', pendingSince: '17/11/2026',
      posts: [
        JoinPost(JoinPostKind.pin, 'Giải đôi nam nữ cuối tháng 11', 'Ban chuyên môn · 👍 🔥 27'),
        JoinPost(JoinPostKind.video, 'Trận chung kết nội bộ tháng 10', '33 lượt thích'),
        JoinPost(JoinPostKind.find, 'CN này mở thêm 1 sân cho khách', '8 bình luận'),
      ],
    ),
  };

  static const inviteSmashers = ClubInviteInfo(id: 'smashers-q7', name: 'CLB Smashers Q7', mono: 'SQ7', palette: MonoPalettes.lime, code: 'Q7SMSH', mode: JoinMode.approve, uses: 5, pending: 1, pendingWho: 'Lê Mai Trang ›');
  static const invitePmh = ClubInviteInfo(id: 'pmh', name: 'Cầu Lông Sáng Phú Mỹ Hưng', mono: 'PMH', palette: MonoPalettes.gold, code: 'PMH6AM', mode: JoinMode.approve, uses: 3, pending: 3, pendingWho: 'Xem 3 yêu cầu ›');

  static const joinRequest = ClubJoinRequest(
    player: Canon.pendingMember,
    sentLine: 'Gửi hôm nay 08:40 · qua link mời của Bích Phương',
    message: '“Em chơi ở Q7 được 1 năm, muốn tham gia lịch T5 và CN ạ.”',
  );
}

final myPendingRequestsProvider = Provider<List<MyPendingRequest>>((_) => ClubMock.pending);
final myInvitationsProvider = Provider<List<MyInvitation>>((_) => ClubMock.invitations);
final discoverClubsProvider = Provider<List<DiscoverClub>>((_) => ClubMock.discover);
final joinClubByCodeProvider = Provider.family<JoinClubInfo?, String>((_, code) => ClubMock.join[code.toUpperCase()]);
final clubInviteInfoProvider = Provider.family<ClubInviteInfo, String>((_, id) => id == 'pmh' ? ClubMock.invitePmh : ClubMock.inviteSmashers);
final clubJoinRequestProvider = Provider<ClubJoinRequest>((_) => ClubMock.joinRequest);
