// Approval-centre mock (prototype/pages/wallet/approvals.html). Codes/amounts come from Canon.expenses.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';

class ApprovalStep {
  const ApprovalStep({required this.approverId, required this.label, required this.note, required this.done});
  final String approverId;
  final String label;
  final String note;
  final bool done;
}

class ApprovalRequest {
  const ApprovalRequest({
    required this.expense,
    required this.creatorId,
    required this.when,
    required this.category,
    required this.categoryIcon,
    required this.payeeName,
    required this.payeeBank,
    required this.fileName,
    required this.fileMeta,
    required this.fileToast,
    required this.payeeFull,
    required this.steps,
  });
  final ExpenseSummary expense;
  final String creatorId;
  final String when;
  final String category;
  final String categoryIcon; // court · shuttle
  final String payeeName, payeeBank, fileName, fileMeta, fileToast, payeeFull;
  final List<ApprovalStep> steps;

  String get code => expense.code;
  int get amount => expense.amount;
  int get need => expense.approvalsNeeded;
}

abstract final class ApprovalsMock {
  static final pending = <ApprovalRequest>[
    ApprovalRequest(
      expense: Canon.expenses[0],
      creatorId: 'TK',
      when: 'hôm nay 10:05',
      category: 'Cầu',
      categoryIcon: 'shuttle',
      payeeName: 'VNB Sports Q7',
      payeeBank: 'Vietcombank •••• 3391',
      fileName: 'hoadon_vnb_q7_1911.jpg',
      fileMeta: 'Hoá đơn bán lẻ · 1,2 MB',
      fileToast: 'Mở ảnh hoá đơn (giả lập)',
      payeeFull: 'VNB Sports Q7 · Vietcombank •••• 3391',
      steps: const [ApprovalStep(approverId: 'LN', label: 'Lan Ngọc · Thủ quỹ', note: 'Bước 1/1 · chờ duyệt', done: false)],
    ),
    ApprovalRequest(
      expense: Canon.expenses[1],
      creatorId: 'BP',
      when: 'hôm qua 21:15',
      category: 'Sân',
      categoryIcon: 'court',
      payeeName: 'Sân Tân Phong · đặt cọc',
      payeeBank: 'BIDV •••• 2718',
      fileName: 'baogia_tanphong_giai_T12.pdf',
      fileMeta: 'Báo giá 4 sân × 5 giờ · 120.000 ₫/h',
      fileToast: 'Mở báo giá (giả lập)',
      payeeFull: 'Sân Cầu Lông Tân Phong · BIDV •••• 2718',
      steps: const [
        ApprovalStep(approverId: 'MH', label: 'Minh Hoàng · Chủ nhiệm', note: 'Bước 1/2 · đã duyệt hôm nay 08:40', done: true),
        ApprovalStep(approverId: 'LN', label: 'Lan Ngọc · Thủ quỹ', note: 'Bước 2/2 · chờ duyệt', done: false),
      ],
    ),
  ];

  static const rejectReasons = ['Thiếu hoá đơn / chứng từ', 'Số tiền không khớp hoá đơn', 'Chưa được Ban chủ nhiệm đồng ý', 'Khác'];
}

final approvalRequestsProvider = Provider<List<ApprovalRequest>>((_) => ApprovalsMock.pending);
