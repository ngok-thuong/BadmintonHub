// Mock data for the system state screens (/offline, /states).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

class PendingChange {
  const PendingChange({required this.title, required this.sub, required this.icon, required this.bg, required this.fg, this.mono});
  final String title, sub;
  final String? mono; // numeric part rendered with the num font (e.g. a score)
  final IconData icon;
  final Color bg, fg;
}

abstract final class OfflineMock {
  static const errorCode = 'SC-500-8QXK';
  static const pending = <PendingChange>[
    PendingChange(title: 'Tỉ số game 2: ', mono: '14–12', sub: 'Trận xếp hạng tối nay · Đội A – Đội B', icon: Symbols.scoreboard_rounded, bg: Color(0xFFF4FFD1), fg: Color(0xFF5E7A00)),
    PendingChange(title: 'Điểm danh 7 người', sub: 'Giao lưu thường kỳ Thứ 5 · 19:30', icon: Symbols.how_to_reg_rounded, bg: Color(0xFFE6EDFF), fg: Color(0xFF1E5BFF)),
    PendingChange(title: '1 bình luận nháp', sub: 'Bài video pha smash của Bích Phương', icon: Symbols.chat_bubble_rounded, bg: Color(0xFFFFF4D1), fg: Color(0xFF9A6A00)),
  ];
}

final pendingChangesProvider = Provider<List<PendingChange>>((_) => OfflineMock.pending);
