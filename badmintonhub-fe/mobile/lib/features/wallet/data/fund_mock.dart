// Feature mock data for the club fund (Smashers Q7) — mirrors docs/design/CANON.md "Quỹ CLB Smashers Q7"
// and prototype/pages/wallet/*.html. Screens read it through the providers at the bottom.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';

enum TxType { income, expense, hold }

class FundMonth {
  const FundMonth(this.label, this.income, this.expense);
  final String label;
  final int income; // ₫
  final int expense; // ₫
  int get net => income - expense;
}

class ExpenseSlice {
  const ExpenseSlice(this.name, this.amount, this.percent, this.colorValue);
  final String name;
  final int amount;
  final int percent;
  final int colorValue;
}

class FundTx {
  const FundTx({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.sheetTitle,
    required this.amount,
    required this.kind,
    required this.detail,
    required this.reason,
    required this.ref,
    required this.chip,
    this.initials,
    this.tint = 0,
    this.icon,
    this.entryId,
    this.reversed = false,
    this.hasReceipt = false,
    this.recordedBy,
  });
  final TxType type;
  final String title, subtitle, sheetTitle, kind, detail, reason, ref, chip;

  /// Signed amount in ₫ (holds are positive but shown in gold).
  final int amount;

  /// Leading avatar (member top-ups) or icon key.
  final String? initials;
  final int tint;
  final String? icon; // hold · water · court · refund · expense · reversal · topup

  /// API rows: journal entry id (the detail sheet loads GET /journal-entries/{id}), labels from LedgerRowOut.
  final String? entryId;
  final bool reversed, hasReceipt;
  final String? recordedBy;
}

class FundTxGroup {
  const FundTxGroup(this.label, this.net, this.items);
  final String label;
  final int net;
  final List<FundTx> items;
}

abstract final class FundMock {
  /// Thu/chi 6 tháng (₫). T11 tính đến 19/11.
  static const months = <FundMonth>[
    FundMonth('T6', 3600000, 3150000),
    FundMonth('T7', 3900000, 3420000),
    FundMonth('T8', 3300000, 3600000),
    FundMonth('T9', 3750000, 3200000),
    FundMonth('T10', 3600000, 3900000),
    FundMonth('T11', 2250000, 1640000),
  ];

  static const expenseMix = <ExpenseSlice>[
    ExpenseSlice('Sân', 1040000, 63, 0xFF1E5BFF),
    ExpenseSlice('Cầu', 360000, 22, 0xFF0B1026),
    ExpenseSlice('Nước', 160000, 10, 0xFFB8E62E),
    ExpenseSlice('Khác', 80000, 5, 0xFFFFC83D),
  ];

  static const ledger = <FundTxGroup>[
    FundTxGroup('Hôm nay · 19/11', 150000, [
      FundTx(
        type: TxType.hold,
        title: 'Tạm giữ buổi tối nay',
        subtitle: 'Giao lưu Thứ 5 · sân 3 & 4',
        sheetTitle: 'Tạm giữ chi phí buổi tối nay',
        amount: Canon.fundHeld,
        kind: 'Tạm giữ',
        detail: 'Hôm nay · 07:00 · tự động',
        reason: 'Sân 480.000 + cầu 150.000 + nước 40.000. Tất toán sau buổi theo danh sách check-in.',
        ref: 'HOLD-1119',
        chip: 'Tạm giữ',
        icon: 'hold',
      ),
      FundTx(
        type: TxType.income,
        title: 'Thu Hà nạp quỹ',
        subtitle: '09:12 · SMQ7 R4M8TD',
        sheetTitle: 'Thu Hà nạp quỹ',
        amount: 150000,
        kind: 'Nạp quỹ',
        detail: 'Hôm nay · 09:12 · VietinBank báo có',
        reason: 'Khớp nội dung SMQ7 R4M8TD. Quỹ tháng 11.',
        ref: 'SMQ7 R4M8TD',
        chip: 'Đã khớp',
        initials: 'TH',
        tint: 4,
      ),
    ]),
    FundTxGroup('Hôm qua · 18/11', -120000, [
      FundTx(
        type: TxType.expense,
        title: 'Tiền nước buổi 18/11',
        subtitle: '#EXP-1041 · Lan Ngọc duyệt',
        sheetTitle: 'Chi tiền nước buổi 18/11',
        amount: -120000,
        kind: 'Chi · Nước',
        detail: '18/11 · 21:40 · Lan Ngọc duyệt',
        reason: '#EXP-1041. Lan Ngọc chuyển khoản từ VietinBank •••• 8012, đã đính kèm biên lai.',
        ref: '#EXP-1041',
        chip: 'Biên lai',
        icon: 'water',
      ),
    ]),
    FundTxGroup('Thứ Ba · 17/11', -370000, [
      FundTx(
        type: TxType.income,
        title: 'Minh Quân nạp quỹ',
        subtitle: '08:03 · SMQ7 9HC2WE',
        sheetTitle: 'Minh Quân nạp quỹ',
        amount: 150000,
        kind: 'Nạp quỹ',
        detail: '17/11 · 08:03 · VietinBank báo có',
        reason: 'Khớp nội dung SMQ7 9HC2WE. Quỹ tháng 11.',
        ref: 'SMQ7 9HC2WE',
        chip: 'Đã khớp',
        initials: 'MQ',
        tint: 5,
      ),
      FundTx(
        type: TxType.expense,
        title: 'Tiền sân buổi 17/11',
        subtitle: '#EXP-1040 · Sân Tân Phong',
        sheetTitle: 'Chi tiền sân buổi 17/11',
        amount: -520000,
        kind: 'Chi · Sân',
        detail: '17/11 · 22:05 · Lan Ngọc duyệt',
        reason: '#EXP-1040. Sân Tân Phong, sân 3 & 4. Đã đính kèm biên lai chuyển khoản.',
        ref: '#EXP-1040',
        chip: 'Biên lai',
        icon: 'court',
      ),
    ]),
    FundTxGroup('Thứ Hai · 16/11', -150000, [
      FundTx(
        type: TxType.expense,
        title: 'Hoàn tiền chuyển trùng',
        subtitle: 'Hồng Đào · quỹ T11 nộp 2 lần',
        sheetTitle: 'Hoàn tiền chuyển trùng · Hồng Đào',
        amount: -150000,
        kind: 'Hoàn tiền',
        detail: '16/11 · 10:30 · Lan Ngọc chuyển trả',
        reason: 'Hồng Đào chuyển quỹ T11 hai lần. Thủ quỹ chuyển trả 150.000 ₫ từ tài khoản CLB, tiền ra khỏi quỹ nên mang dấu trừ.',
        ref: 'RF-0216',
        chip: 'Hoàn tiền',
        icon: 'refund',
      ),
    ]),
  ];

  // Top-up (VietQR)
  static const topupCode = 'SMQ7 K7P2QX';
  static const bankAccountNo = '108822468012';
  static const bankAccountDisplay = '1088 2246 8012';
  static const bankBin = '970415'; // VietinBank (BIN placeholder)
  static const topupAmount = Canon.monthlyDues;

  /// Stable sample VietQR (EMVCo-style) payload for [amount] — sample data, not a live account.
  static String vietQrPayload(int amount) {
    String f(String id, String v) => '$id${v.length.toString().padLeft(2, '0')}$v';
    final merchant = f('00', 'A000000727') + f('01', f('00', bankBin) + f('01', bankAccountNo)) + f('02', 'QRIBFTTA');
    final body =
        f('00', '01') +
        f('01', '12') +
        f('38', merchant) +
        f('53', '704') +
        f('54', '$amount') +
        f('58', 'VN') +
        f('62', f('08', topupCode.replaceAll(' ', '')));
    final withTag = '${body}6304';
    return withTag + _crc16(withTag);
  }

  static String _crc16(String s) {
    var crc = 0xFFFF;
    for (final c in s.codeUnits) {
      crc ^= c << 8;
      for (var i = 0; i < 8; i++) {
        crc = (crc & 0x8000) != 0 ? ((crc << 1) ^ 0x1021) & 0xFFFF : (crc << 1) & 0xFFFF;
      }
    }
    return crc.toRadixString(16).toUpperCase().padLeft(4, '0');
  }

  // Debt grace (Lê Quốc Anh)
  /// (label, amount, overdue) — sums to Lê Quốc Anh's 350.000 ₫.
  static const debtItems = <(String, int, bool)>[('Quỹ tháng 10', 150000, true), ('Quỹ tháng 11', 150000, true), ('Buổi giao lưu 12/11', 50000, false)];
  static final graceDeadline = DateTime(2026, 11, 26, 23, 59);
}

final fundMonthsProvider = Provider<List<FundMonth>>((_) => FundMock.months);
final expenseMixProvider = Provider<List<ExpenseSlice>>((_) => FundMock.expenseMix);
final debtItemsProvider = Provider<List<(String, int, bool)>>((_) => FundMock.debtItems);
final fundLedgerProvider = Provider<List<FundTxGroup>>((_) => FundMock.ledger);
