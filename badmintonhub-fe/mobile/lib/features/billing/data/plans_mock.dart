// CLB Pro pricing (CANON.md "Gói CLB Pro (giá thử nghiệm)").
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum BillingCycle { month, year }

class ProPlan {
  const ProPlan({required this.monthly, required this.yearly, required this.freeMemberLimit, required this.trialDays, required this.renewDate});
  final int monthly, yearly, freeMemberLimit, trialDays;
  final String renewDate;

  int price(BillingCycle c) => c == BillingCycle.year ? yearly : monthly;

  /// Monthly cost per member, rounded to the nearest 100 ₫ (24 TV, năm → ~5.200 ₫).
  int perHead(BillingCycle c, int members) {
    final perMonth = c == BillingCycle.year ? yearly / 12 : monthly.toDouble();
    return ((perMonth / members) / 100).round() * 100;
  }

  /// Yearly price per month rounded to 1.000 ₫ (~124.000 ₫).
  int get yearlyPerMonth => ((yearly / 12) / 1000).round() * 1000;
}

const proPlan = ProPlan(monthly: 149000, yearly: 1490000, freeMemberLimit: 20, trialDays: 30, renewDate: '19/12/2026');

const proComparison = <(String, String, String)>[
  // feature, free ('✓' / '✗' / text), pro
  ('Số thành viên', '20', 'Không giới hạn'),
  ('Lịch, điểm danh, ghi điểm', '✓', '✓'),
  ('Bảng xếp hạng Elo', 'Cơ bản', 'Đầy đủ'),
  ('Quỹ & VietQR tự đối soát', '✗', '✓'),
  ('Duyệt chi nhiều cấp', '✗', '✓'),
  ('Nhật ký kiểm toán', '✗', '✓'),
  ('Giải đấu nội bộ', '✗', '✓'),
  ('Mã QR mời', 'Giới hạn', 'Không giới hạn'),
  ('Xuất Excel/PDF', '✗', '✓'),
  ('Hỗ trợ', 'Tiêu chuẩn', 'Ưu tiên'),
];

final proPlanProvider = Provider<ProPlan>((_) => proPlan);
