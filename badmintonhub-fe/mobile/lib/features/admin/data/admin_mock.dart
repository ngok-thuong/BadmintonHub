// Feature mock data for phân quyền & nhật ký bảo mật (Smashers Q7) — mirrors docs/design/CANON.md ("Audit")
// and prototype/pages/admin/*.html. Screens read it through the providers at the bottom.
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AccessRole { chairman, treasurer, referee, member }

extension AccessRoleLabel on AccessRole {
  String get label => switch (this) {
    AccessRole.chairman => 'Chủ nhiệm',
    AccessRole.treasurer => 'Thủ quỹ',
    AccessRole.referee => 'Ban chuyên môn',
    AccessRole.member => 'Thành viên',
  };
  String get description => switch (this) {
    AccessRole.chairman => 'Toàn quyền CLB: cấu hình quỹ, gán vai trò, người duyệt thứ hai cho khoản lớn.',
    AccessRole.treasurer => 'Duyệt chi trong hạn mức, gạch nợ, nhắc phí, xuất sao kê.',
    AccessRole.referee => 'Ghép cặp theo Elo, ghi tỉ số, điều hành giải nội bộ.',
    AccessRole.member => 'Đăng ký buổi, nạp quỹ, xem sao kê công khai.',
  };
}

class AccessMember {
  const AccessMember({
    required this.key,
    required this.name,
    required this.initials,
    required this.tint,
    required this.role,
    required this.tier,
    this.elo,
    this.me = false,
    this.limit,
    this.scale,
    this.eloAdj = false,
    this.draw = true,
    this.debt = 0,
    this.isNew = false,
  });
  final String key, name, initials, tier;
  final int tint;
  final AccessRole role;
  final int? elo;
  final bool me;
  final int? limit;
  final int? scale;
  final bool eloAdj, draw;
  final int debt;
  final bool isNew;
}

class AccessPerm {
  const AccessPerm(this.name, this.roles, [this.note]);
  final String name;
  final List<AccessRole> roles;
  final String? note;
}

class TourneyScale {
  const TourneyScale(this.name, this.pairs);
  final String name;
  final int pairs;
}

enum AuditType { role, spend, login, member }

enum AuditTone { ink, gold, coral, court }

class AuditEvent {
  const AuditEvent({
    required this.type,
    required this.icon,
    required this.chip,
    required this.tone,
    required this.code,
    required this.time,
    required this.title,
    this.subtitle,
    this.isNew = false,
    this.diff,
    this.authChips = false,
    this.device,
    this.loginNote = false,
    this.id,
    this.authMethod,
  });
  final AuditType type;
  final String icon; // key mapped to a Symbol in the screen
  final String chip;
  final AuditTone tone;
  final String code, time, title;
  final String? subtitle;
  final bool isNew;
  final (String, String)? diff;
  final bool authChips;
  final String? device;
  final bool loginNote;

  /// API only: audit row id (detail route) and how the actor authenticated (`password`, `otp`, …).
  final String? id;
  final String? authMethod;
}

class AuditDay {
  const AuditDay(this.label, this.events);
  final String label;
  final List<AuditEvent> events;
}

class HashBlock {
  const HashBlock(this.id, this.hash, this.label, {this.current = false, this.pendingNext = false});
  final String id, hash, label;
  final bool current, pendingNext;
}

abstract final class AdminMock {
  static const _all = AccessRole.values;
  static const members = <String, AccessMember>{
    'mh': AccessMember(key: 'mh', name: 'Minh Hoàng', initials: 'MH', tint: 0, role: AccessRole.chairman, elo: 1612, tier: 'Bạch Kim II'),
    'hn': AccessMember(key: 'hn', name: 'Hải Nam', initials: 'HN', tint: 1, role: AccessRole.member, elo: 1548, tier: 'Bạch Kim III'),
    'bp': AccessMember(key: 'bp', name: 'Bích Phương', initials: 'BP', tint: 2, role: AccessRole.referee, elo: 1486, tier: 'Vàng I', scale: 2, eloAdj: true),
    'tk': AccessMember(key: 'tk', name: 'Tuấn Kiệt', initials: 'TK', tint: 0, role: AccessRole.referee, elo: 1420, tier: 'Vàng II', scale: 1, me: true),
    'ln': AccessMember(key: 'ln', name: 'Lan Ngọc', initials: 'LN', tint: 4, role: AccessRole.treasurer, elo: 1395, tier: 'Vàng II', limit: 2000000),
    'mq': AccessMember(key: 'mq', name: 'Minh Quân', initials: 'MQ', tint: 3, role: AccessRole.member, elo: 1372, tier: 'Vàng II'),
    'vd': AccessMember(key: 'vd', name: 'Văn Đức', initials: 'VĐ', tint: 5, role: AccessRole.member, elo: 1338, tier: 'Vàng III'),
    'hon': AccessMember(key: 'hon', name: 'Hoàng Nam', initials: 'HoN', tint: 0, role: AccessRole.member, elo: 1305, tier: 'Vàng III'),
    'hd': AccessMember(key: 'hd', name: 'Hồng Đào', initials: 'HĐ', tint: 2, role: AccessRole.member, elo: 1262, tier: 'Bạc I'),
    'qa': AccessMember(key: 'qa', name: 'Lê Quốc Anh', initials: 'QA', tint: 3, role: AccessRole.member, elo: 1240, tier: 'Bạc I', debt: 350000),
    'mt': AccessMember(key: 'mt', name: 'Lê Mai Trang', initials: 'MT', tint: 4, role: AccessRole.member, tier: 'Chưa có hạng', isNew: true),
  };

  static const chairmanName = 'Minh Hoàng';

  static const perms = [
    AccessPerm('Xem sao kê quỹ công khai', _all),
    AccessPerm('Đăng ký buổi giao lưu', _all),
    AccessPerm('Ghép cặp & ghi tỉ số trận', [AccessRole.chairman, AccessRole.referee]),
    AccessPerm('Điều hành giải nội bộ', [AccessRole.chairman, AccessRole.referee]),
    AccessPerm('Duyệt chi trong hạn mức', [AccessRole.chairman, AccessRole.treasurer]),
    AccessPerm('Gạch nợ & nhắc phí thành viên', [AccessRole.chairman, AccessRole.treasurer]),
    AccessPerm('Duyệt thành viên mới', [AccessRole.chairman, AccessRole.treasurer]),
    AccessPerm('Gán vai trò & cấp hạn mức', [AccessRole.chairman]),
    AccessPerm('Đổi tài khoản nhận tiền CLB', [], 'Cần biểu quyết của CLB'),
  ];

  static const scales = [TourneyScale('Nội bộ', 8), TourneyScale('Mini Cup', 16), TourneyScale('Mở rộng', 32), TourneyScale('Giải lớn', 64)];

  /// Công nợ của Lê Quốc Anh (tổng 350.000 ₫).
  static const debtLines = [('Quỹ tháng 10', 150000), ('Quỹ tháng 11', 150000), ('Buổi giao lưu 12/11', 50000)];

  static const log = [
    AuditDay('Hôm nay · 19/11', [
      AuditEvent(
        type: AuditType.role,
        icon: 'admin',
        chip: 'Đổi hạn mức',
        tone: AuditTone.ink,
        code: 'AUD-88219',
        time: '10:24',
        title: 'Minh Hoàng nâng hạn mức duyệt chi của Lan Ngọc',
        isNew: true,
        diff: ('1.000.000 ₫', '2.000.000 ₫'),
        authChips: true,
        device: 'iPhone 15 · 113.161.xx.xx',
      ),
      AuditEvent(
        type: AuditType.spend,
        icon: 'payments',
        chip: 'Nạp quỹ',
        tone: AuditTone.gold,
        code: 'TXN-5521',
        time: '09:12',
        title: 'Đối soát khoản nạp 150.000 ₫ của Lê Mai Trang',
        subtitle: 'VietinBank •••• 8012 · nội dung SMQ7 K7P2QX · tự khớp',
      ),
      AuditEvent(
        type: AuditType.member,
        icon: 'person_add',
        chip: 'Yêu cầu tham gia',
        tone: AuditTone.court,
        code: 'MEM-4412',
        time: '08:40',
        title: 'Lê Mai Trang gửi yêu cầu vào CLB',
        subtitle: 'Qua link mời của Bích Phương · đang chờ duyệt',
      ),
    ]),
    AuditDay('Hôm qua · 18/11', [
      AuditEvent(
        type: AuditType.spend,
        icon: 'quote',
        chip: 'Tạo yêu cầu chi',
        tone: AuditTone.gold,
        code: 'EXP-1043',
        time: '21:40',
        title: 'Bích Phương: Thuê sân giải nội bộ tháng 12 · 2.400.000 ₫',
        subtitle: 'Cần 2 người duyệt: Lan Ngọc + Minh Hoàng',
      ),
      AuditEvent(
        type: AuditType.login,
        icon: 'login',
        chip: 'Đăng nhập lạ',
        tone: AuditTone.coral,
        code: 'SEC-9902',
        time: '20:58',
        title: 'Lan Ngọc đăng nhập trên thiết bị mới',
        subtitle: 'Samsung Galaxy S23 · 171.244.xx.xx',
        loginNote: true,
      ),
      AuditEvent(
        type: AuditType.spend,
        icon: 'payments',
        chip: 'Duyệt chi',
        tone: AuditTone.gold,
        code: 'EXP-1041',
        time: '20:05',
        title: 'Lan Ngọc duyệt tiền nước 18/11 · 120.000 ₫',
        subtitle: '1 người duyệt · dưới hạn mức',
      ),
    ]),
    AuditDay('17/11', [
      AuditEvent(type: AuditType.spend, icon: 'payments', chip: 'Duyệt chi', tone: AuditTone.gold, code: 'EXP-1039', time: '22:10', title: 'Lan Ngọc duyệt tiền sân 17/11 · 520.000 ₫'),
      AuditEvent(
        type: AuditType.role,
        icon: 'sports',
        chip: 'Thẩm quyền',
        tone: AuditTone.ink,
        code: 'AUD-88171',
        time: '16:30',
        title: 'Minh Hoàng cấp quyền bốc thăm giải cho Tuấn Kiệt',
        subtitle: 'Ban chuyên môn · quy mô tối đa Mini Cup (16 cặp)',
      ),
    ]),
    AuditDay('13/11', [
      AuditEvent(
        type: AuditType.role,
        icon: 'block',
        chip: 'Hạn chế quyền',
        tone: AuditTone.coral,
        code: 'AUD-88102',
        time: '00:05',
        title: 'Hệ thống hạn chế quyền của Lê Quốc Anh',
        subtitle: 'Nợ 350.000 ₫ vượt ngưỡng 300.000 ₫ · tự gỡ khi tất toán',
      ),
      AuditEvent(type: AuditType.member, icon: 'remind', chip: 'Nhắc phí', tone: AuditTone.court, code: 'MEM-4398', time: '00:05', title: 'Gửi nhắc nợ VietQR tới Lê Quốc Anh'),
    ]),
  ];

  static const chain = [
    HashBlock('#88217', 'c71a…03bd', '17/11'),
    HashBlock('#88218', '4be0…19c2', 'Trước'),
    HashBlock('#88219', '9f2c…a71e', 'Bản này', current: true),
    HashBlock('#88220', 'đang chờ…', 'Tiếp', pendingNext: true),
  ];
}

final accessMembersProvider = Provider<Map<String, AccessMember>>((_) => AdminMock.members);
final accessPermsProvider = Provider<List<AccessPerm>>((_) => AdminMock.perms);
final auditLogProvider = Provider<List<AuditDay>>((_) => AdminMock.log);
final hashChainProvider = Provider<List<HashBlock>>((_) => AdminMock.chain);
