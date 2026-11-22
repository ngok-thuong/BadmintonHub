// Mock data for the sessions feature (CANON.md: buổi tối nay, buổi Thứ 7 22/11, mã 8QXK2M / R4TW7N, khách Gia Bảo / Phúc An).
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';

enum CalKind { mine, club, open, full, other, past }

class CalSession {
  const CalSession({
    required this.kind,
    required this.club,
    required this.title,
    required this.time,
    required this.venue,
    required this.addr,
    required this.dist,
    required this.filled,
    required this.cap,
    required this.fee,
    this.wait = 0,
    this.elo,
    this.note,
    this.id = 'tonight',
    this.venueId,
    this.slotNo,
    this.clubId,
    this.clubFlag,
    this.waitlisted = false,
    this.live = false,
  });
  final CalKind kind;
  final String club, title, time, venue, addr, dist;
  final int filled, cap, fee, wait;
  final String? elo, note;

  /// Route id (`/sessions/:id`); CANON mock cards all open the "tonight" session.
  final String id;
  final String? venueId, clubId;

  /// My slot number when [kind] is [CalKind.mine].
  final int? slotNo;

  /// API: belongs to one of my clubs (mock: derived from the club name).
  final bool? clubFlag;

  /// I'm on this session's waitlist.
  final bool waitlisted;

  /// Built from the API (actions call the backend instead of the prototype toasts).
  final bool live;

  bool get isClub => clubFlag ?? club == 'CLB Smashers Q7';
  bool get hasSlot => kind != CalKind.past && filled < cap;
  int get startHour => int.parse(time.split(':').first);
}

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);
int diffDays(DateTime d) => _d(d).difference(_d(Canon.today)).inDays;

/// Sessions on a given day (prototype calendar.html `sessionsOn`). Smashers plays T3 · T5 · T7 · CN, IT SG on Saturday 08:00.
List<CalSession> sessionsOn(DateTime d) {
  final out = <CalSession>[];
  final wd = d.weekday; // 1 = Mon … 7 = Sun
  final diff = diffDays(d);
  final past = diff < 0;
  if (wd == DateTime.saturday) {
    out.add(CalSession(
      kind: past ? CalKind.past : diff == 2 ? CalKind.full : CalKind.other,
      club: 'Hội Cầu Lông IT SG',
      title: 'Giao lưu sáng Thứ Bảy',
      time: '08:00 – 10:00',
      venue: 'Sân Thần Sơn · sân 5',
      addr: '5 Trường Sơn, Tân Bình',
      dist: '9,8 km',
      filled: diff == 2 || past ? 8 : 6,
      cap: 8,
      wait: diff == 2 ? 1 : 0,
      fee: 60000,
    ));
  }
  if (diff == 0) {
    out.add(const CalSession(
      kind: CalKind.open,
      club: 'Kèo mở · Gia Bảo',
      title: 'Kèo mở Bạc – Vàng',
      time: '17:30 – 19:30',
      venue: 'Sân Kỳ Hòa · sân 2',
      addr: '824 Sư Vạn Hạnh, Q10',
      dist: '6,4 km',
      filled: 5,
      cap: 8,
      fee: 55000,
      elo: '1.100 – 1.499',
      note: 'Đã gồm sân & cầu, không chia thêm',
    ));
  }
  if (const [DateTime.tuesday, DateTime.thursday, DateTime.saturday, DateTime.sunday].contains(wd)) {
    final sun = wd == DateTime.sunday;
    out.add(CalSession(
      kind: diff == 0 ? CalKind.mine : past ? CalKind.past : CalKind.club,
      club: 'CLB Smashers Q7',
      title: 'Giao lưu thường kỳ ${sun ? 'Chủ nhật' : 'Thứ ${wd + 1}'}',
      time: sun ? '07:00 – 09:00' : '19:30 – 21:30',
      venue: 'Sân Tân Phong · sân 3 & 4',
      addr: '12 Nguyễn Thị Thập, Q7',
      dist: '1,2 km',
      filled: diff == 0 ? 7 : past ? 8 : diff <= 3 ? 5 : 3,
      cap: 8,
      fee: 65000,
    ));
  }
  return out;
}

final sessionsOnProvider = Provider.family<List<CalSession>, DateTime>((ref, d) => sessionsOn(d));

// ── Session detail roster (CANON order, MH already checked in) ──
class RosterEntry {
  const RosterEntry(this.player, {this.checkedIn = false});
  final Player player;
  final bool checkedIn;
}

final tonightRosterProvider = Provider<List<RosterEntry>>((ref) => [
      for (final id in Canon.tonight.registered) RosterEntry(Canon.byId(id), checkedIn: id == 'MH'),
    ]);

// ── Invite / join: one QR + code per date of the recurring session ──
class InviteDate {
  const InviteDate({
    required this.key,
    required this.code,
    required this.title,
    required this.kicker,
    required this.dayShort,
    required this.dayLong,
    required this.time,
    required this.short,
    required this.court,
    required this.courtShort,
    required this.start,
    required this.fixedDeadline,
    required this.fixedLabel,
    required this.fixedText,
    required this.deadlineMode,
    required this.cap,
    required this.filled,
    required this.scans,
    required this.regs,
    required this.freeUntil,
    required this.costNote,
  });
  final String key, code, title, kicker, dayShort, dayLong, time, short, court, courtShort;
  final DateTime start, fixedDeadline;
  final String fixedLabel, fixedText;
  final String deadlineMode; // fixed | 1h | start
  final int cap, filled, scans, regs;
  final String freeUntil, costNote;

  String get link => 'https://smashclub.app/s/$code';
}

final inviteDatesProvider = Provider<List<InviteDate>>((ref) => [
      InviteDate(
        key: 'tonight',
        code: Canon.tonight.inviteCode,
        title: 'Giao lưu thường kỳ Thứ 5',
        kicker: 'Tối nay',
        dayShort: 'Thứ 5 · 19/11',
        dayLong: 'Thứ Năm, 19/11',
        time: 'Thứ 5 19/11 · 19:30 – 21:30',
        short: 'Thứ 5 19/11 · 19:30 · Sân 3 & 4',
        court: 'Sân Tân Phong · sân 3 & 4',
        courtShort: 'Sân 3 & 4',
        start: DateTime(2026, 11, 19, 19, 30),
        fixedDeadline: DateTime(2026, 11, 19, 18, 30),
        fixedLabel: '18:30',
        fixedText: 'lúc 18:30 hôm nay',
        deadlineMode: 'fixed',
        cap: 8,
        filled: 7,
        scans: 3,
        regs: 1,
        freeUntil: '15:30 hôm nay',
        costNote: 'đã trừ quỹ CLB bù',
      ),
      InviteDate(
        key: 'sat',
        code: 'R4TW7N',
        title: 'Giao lưu thường kỳ Thứ 7',
        kicker: 'Buổi sau',
        dayShort: 'Thứ 7 · 22/11',
        dayLong: 'Thứ Bảy, 22/11',
        time: 'Thứ 7 22/11 · 07:00 – 09:00',
        short: 'Thứ 7 22/11 · 07:00 · Sân 1 & 2',
        court: 'Sân Tân Phong · sân 1 & 2',
        courtShort: 'Sân 1 & 2',
        start: DateTime(2026, 11, 22, 7),
        fixedDeadline: DateTime(2026, 11, 21, 18, 30),
        fixedLabel: '18:30 T6',
        fixedText: 'lúc 18:30 Thứ 6 21/11',
        deadlineMode: 'start',
        cap: 8,
        filled: 3,
        scans: 0,
        regs: 0,
        freeUntil: '03:00 Thứ 7 22/11',
        costNote: 'ước tính, chốt sau buổi',
      ),
    ]);

class InviteActivity {
  const InviteActivity({required this.name, required this.text, required this.time, this.player, this.anonIcon, this.sys, this.wait = false});
  final String name, text, time;
  final Player? player;
  final String? anonIcon; // 'android' | 'iphone'
  final String? sys; // 'new' | 'revoked'
  final bool wait;
}

final tonightActivityProvider = Provider<List<InviteActivity>>((ref) => [
      InviteActivity(name: 'Văn Đức', text: 'Giữ slot #7 qua mã', time: '14:05', player: Canon.byId('VD')),
      const InviteActivity(name: 'Lượt quét', text: 'Khách · chưa đăng ký', time: '12:31', anonIcon: 'android'),
      const InviteActivity(name: 'Lượt quét', text: 'Khách · chưa đăng ký', time: '11:18', anonIcon: 'iphone'),
    ]);

/// People who "scan" when the organiser taps "+1 đăng ký" (simulation).
const inviteQueue = <(String, String, int, int)>[
  ('HĐ', 'Hồng Đào', 1262, 2),
  ('HoN', 'Hoàng Nam', 1305, 0),
  ('TH', 'Thu Hà', 1350, 4),
  ('ĐT', 'Đức Thịnh', 1455, 0),
  ('GB', 'Gia Bảo', 1290, 2),
  ('KL', 'Khánh Linh', 1380, 5),
];

// ── Join landing personas (?state=…) ──
enum JoinState { normal, full, nonmember, elo, debt, registered, expired }

class JoinPersona {
  const JoinPersona(this.label, this.elo, this.tier, {this.member = true, this.debt = false});
  final String label;
  final int elo;
  final String tier;
  final bool member;
  final bool debt;
}

const joinPersonas = <JoinState, JoinPersona>{
  JoinState.normal: JoinPersona('Gia Bảo · Thành viên CLB · Elo 1.380 · chưa đăng ký buổi', 1380, 'Vàng II'),
  JoinState.full: JoinPersona('Gia Bảo · Thành viên CLB · Elo 1.380 · buổi đã đủ 8/8', 1380, 'Vàng II'),
  JoinState.nonmember: JoinPersona('Phúc An · khách chưa vào CLB · Elo 1.385', 1385, 'Vàng II', member: false),
  JoinState.elo: JoinPersona('Khách chưa vào CLB · Elo 1.180 (Bạc III)', 1180, 'Bạc III', member: false),
  JoinState.debt: JoinPersona('Lê Quốc Anh · Thành viên · đang nợ 350.000 ₫', 1240, 'Bạc I', debt: true),
  JoinState.registered: JoinPersona('Tuấn Kiệt · đã giữ slot #4', 1420, 'Vàng II'),
  JoinState.expired: JoinPersona('Mã đã hết hạn hoặc bị huỷ', 1420, 'Vàng II'),
};

const joinStateLabels = <JoinState, String>{
  JoinState.normal: 'Còn slot',
  JoinState.full: 'Hết slot',
  JoinState.nonmember: 'Chưa vào CLB',
  JoinState.elo: 'Ngoài Elo',
  JoinState.debt: 'Đang nợ',
  JoinState.registered: 'Đã đăng ký',
  JoinState.expired: 'Mã hết hạn',
};

/// Known invite codes → date key.
const knownSessionCodes = {'8QXK2M': 'tonight', 'R4TW7N': 'sat'};

/// Saturday roster (CANON: 3 registered).
final satRosterProvider = Provider<List<Player>>((ref) => [Canon.byId('MH'), Canon.byId('BP'), Canon.byId('LN')]);
