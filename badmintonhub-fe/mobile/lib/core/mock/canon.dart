// Canonical sample data — mirrors docs/design/CANON.md. UI-only until the backend is wired.
// Screens must read through providers (lib/core/mock/providers.dart), never import this file directly in widgets
// that will later talk to the API. Feature-specific extra mock data lives in lib/features/<f>/data/*_mock.dart.

enum ClubRole { chairman, treasurer, proCommittee, member, pending }

extension ClubRoleLabel on ClubRole {
  String get label => switch (this) {
        ClubRole.chairman => 'Chủ nhiệm',
        ClubRole.treasurer => 'Thủ quỹ',
        ClubRole.proCommittee => 'Ban chuyên môn',
        ClubRole.member => 'Thành viên',
        ClubRole.pending => 'Chờ duyệt',
      };
}

class Player {
  const Player({required this.id, required this.name, required this.initials, this.elo, this.role = ClubRole.member, this.tint = 0, this.debt = 0, this.isMe = false});
  final String id;
  final String name;
  final String initials;
  final int? elo;
  final ClubRole role;
  final int tint;
  final int debt;
  final bool isMe;

  String get tier => tierOf(elo);
}

/// Continuous tier ladder (CANON): III lowest → I highest.
String tierOf(int? elo) {
  if (elo == null) return '—';
  if (elo < 1100) return 'Đồng';
  if (elo >= 1700) return 'Kim Cương';
  final (name, base) = elo < 1300 ? ('Bạc', 1100) : elo < 1500 ? ('Vàng', 1300) : ('Bạch Kim', 1500);
  final step = (elo - base) ~/ 67; // 0..2
  return '$name ${['III', 'II', 'I'][step.clamp(0, 2)]}';
}

abstract final class Canon {
  static final today = DateTime(2026, 11, 19);

  static const me = Player(id: 'TK', name: 'Tuấn Kiệt', initials: 'TK', elo: 1420, role: ClubRole.proCommittee, isMe: true);

  static const members = <Player>[
    Player(id: 'MH', name: 'Minh Hoàng', initials: 'MH', elo: 1612, role: ClubRole.chairman, tint: 0),
    Player(id: 'HN', name: 'Hải Nam', initials: 'HN', elo: 1548, tint: 1),
    Player(id: 'BP', name: 'Bích Phương', initials: 'BP', elo: 1486, role: ClubRole.proCommittee, tint: 2),
    me,
    Player(id: 'LN', name: 'Lan Ngọc', initials: 'LN', elo: 1395, role: ClubRole.treasurer, tint: 3),
    Player(id: 'MQ', name: 'Minh Quân', initials: 'MQ', elo: 1372, tint: 4),
    Player(id: 'VD', name: 'Văn Đức', initials: 'VĐ', elo: 1338, tint: 5),
    Player(id: 'HoN', name: 'Hoàng Nam', initials: 'HoN', elo: 1305, tint: 0),
    Player(id: 'HD', name: 'Hồng Đào', initials: 'HĐ', elo: 1262, tint: 2),
    Player(id: 'QA', name: 'Lê Quốc Anh', initials: 'QA', elo: 1240, tint: 3, debt: 350000),
  ];
  static const pendingMember = Player(id: 'MT', name: 'Lê Mai Trang', initials: 'MT', role: ClubRole.pending, tint: 4);

  static Player byId(String id) => [...members, pendingMember].firstWhere((p) => p.id == id, orElse: () => members[1]);

  // Clubs
  static const smashers = ClubSummary(
    id: 'smashers-q7', name: 'CLB Smashers Q7', monogram: 'SQ7', members: 24, chairman: 'Minh Hoàng',
    schedule: 'T3 · T5 · T7 · CN', venue: 'Sân Tân Phong, Q7', fund: 3450000, myRole: ClubRole.proCommittee, primary: true,
  );
  static const phuMyHung = ClubSummary(
    id: 'pmh', name: 'Cầu Lông Sáng Phú Mỹ Hưng', monogram: 'PMH', members: 12, chairman: 'Tuấn Kiệt',
    schedule: 'T2 · T4 · T6 06:00', venue: 'Sân Kỳ Hòa, Q10', fund: 640000, myRole: ClubRole.chairman,
  );
  static const itSaigon = ClubSummary(
    id: 'it-sg', name: 'Hội Cầu Lông IT SG', monogram: 'IT', members: 18, chairman: 'Đức Thịnh',
    schedule: 'Thứ 7 · 08:00', venue: 'Sân Thần Sơn', fund: 1200000, myRole: ClubRole.member,
  );

  // Fund (Smashers Q7)
  static const fundTotal = 3450000;
  static const fundHeld = 670000;
  static const fundAvailable = 2780000;
  static const bankMasked = 'VietinBank •••• 8012';
  static const bankHolder = 'CLB SMASHERS Q7';
  static const monthlyDues = 150000;
  static const dualApprovalThreshold = 2000000;

  // Tonight's session
  static final tonight = SessionSummary(
    id: 'tonight',
    title: 'Giao lưu thường kỳ Thứ 5',
    start: DateTime(2026, 11, 19, 19, 30),
    end: DateTime(2026, 11, 19, 21, 30),
    venue: 'Sân Tân Phong',
    courts: 'sân 3 & 4',
    address: '12 Nguyễn Thị Thập, Q7, TP.HCM',
    capacity: 8,
    registered: const ['MH', 'HN', 'BP', 'TK', 'LN', 'MQ', 'VD'],
    costCourt: 480000,
    costShuttle: 150000,
    costWater: 40000,
    subsidy: 150000,
    shuttle: 'Yonex AS40',
    inviteCode: '8QXK2M',
  );

  // Venues
  static const venues = <VenueSummary>[
    VenueSummary(id: 'tan-phong', name: 'Sân Cầu Lông Tân Phong', address: '12 Nguyễn Thị Thập, Q7', courts: 6, priceNormal: 90000, pricePeak: 120000, peak: '17–22h', rating: 4.7, reviews: 312, distanceKm: 1.2),
    VenueSummary(id: 'than-son', name: 'Sân Thần Sơn', address: '5 Trường Sơn, Tân Bình', courts: 8, priceNormal: 100000, pricePeak: 140000, peak: '17–21h', rating: 4.5, reviews: 540, distanceKm: 9.8),
    VenueSummary(id: 'rach-mieu', name: 'Nhà thi đấu Rạch Miễu', address: '1 Hoa Phượng, Phú Nhuận', courts: 10, priceNormal: 110000, pricePeak: 150000, peak: '17–21h', rating: 4.6, reviews: 288, distanceKm: 7.1),
    VenueSummary(id: 'ky-hoa', name: 'Sân Kỳ Hòa', address: '824 Sư Vạn Hạnh, Q10', courts: 5, priceNormal: 80000, pricePeak: 110000, peak: '17–21h', rating: 4.3, reviews: 190, distanceKm: 6.4),
  ];

  // Expense requests
  static const expenses = <ExpenseSummary>[
    ExpenseSummary(code: 'EXP-1042', title: 'Mua 2 hộp cầu Yonex AS40', amount: 1240000, requestedBy: 'Tuấn Kiệt', approvalsNeeded: 1, approvalsDone: 0),
    ExpenseSummary(code: 'EXP-1043', title: 'Thuê sân giải nội bộ tháng 12', amount: 2400000, requestedBy: 'Bích Phương', approvalsNeeded: 2, approvalsDone: 1),
  ];

  // Sample match (tonight, MD ranked): A = TK + MQ (avg 1.396) vs B = VĐ + HN (avg 1.443) → E_A ≈ 0.43
  static const matchTeamA = ['TK', 'MQ'];
  static const matchTeamB = ['VD', 'HN'];
}

class ClubSummary {
  const ClubSummary({required this.id, required this.name, required this.monogram, required this.members, required this.chairman, required this.schedule, required this.venue, required this.fund, required this.myRole, this.primary = false});
  final String id, name, monogram, chairman, schedule, venue;
  final int members, fund;
  final ClubRole myRole;
  final bool primary;
}

class SessionSummary {
  const SessionSummary({required this.id, required this.title, required this.start, required this.end, required this.venue, required this.courts, required this.address, required this.capacity, required this.registered, required this.costCourt, required this.costShuttle, required this.costWater, required this.subsidy, required this.shuttle, required this.inviteCode});
  final String id, title, venue, courts, address, shuttle, inviteCode;
  final DateTime start, end;
  final int capacity, costCourt, costShuttle, costWater, subsidy;
  final List<String> registered;

  int get totalCost => costCourt + costShuttle + costWater;

  /// Per-person fee: ceil((total − subsidy) / n) to a multiple of 1.000 ₫ (ERD §12). 8 → 65.000; 7 → 75.000.
  int feePerPerson(int checkedIn) {
    if (checkedIn <= 0) return 0;
    final raw = (totalCost - subsidy) / checkedIn;
    return ((raw / 1000).ceil()) * 1000;
  }
}

class VenueSummary {
  const VenueSummary({required this.id, required this.name, required this.address, required this.courts, required this.priceNormal, required this.pricePeak, required this.peak, required this.rating, required this.reviews, required this.distanceKm});
  final String id, name, address, peak;
  final int courts, priceNormal, pricePeak, reviews;
  final double rating, distanceKm;
}

class ExpenseSummary {
  const ExpenseSummary({required this.code, required this.title, required this.amount, required this.requestedBy, required this.approvalsNeeded, required this.approvalsDone});
  final String code, title, requestedBy;
  final int amount, approvalsNeeded, approvalsDone;
}
