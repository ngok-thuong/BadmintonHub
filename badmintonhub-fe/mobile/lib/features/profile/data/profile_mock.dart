// Feature mock for profile screens — mirrors prototype/pages/profile/*.html and CANON.md
// ("Người dùng hiện tại", "Đăng nhập, onboarding và tài khoản", "Hồ sơ người chơi mẫu: Hải Nam").
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ProfileBadge {
  const ProfileBadge({required this.title, required this.sub, required this.icon, required this.colors, required this.fg, required this.back, required this.highlight, required this.backIcon, this.locked = false});
  final String title, sub, icon, back, highlight;
  final List<int> colors; // gradient
  final int fg;
  /// Icon colour on the ink back face (text-coral-500 / court-400 / lime-400 / gold-400 / white 50%).
  final int backIcon;
  final bool locked;
}

class MyStats {
  const MyStats({required this.elo, required this.toNextTier, required this.nextTier, required this.tierProgress, required this.matches, required this.wins, required this.streak, required this.eloFrom, required this.joined});
  final int elo, toNextTier, matches, wins, streak, eloFrom;
  final String nextTier, joined;
  final double tierProgress;
  int get losses => matches - wins;
  double get winRate => wins / matches;
}

abstract final class ProfileMock {
  static const stats = MyStats(elo: 1420, toNextTier: 14, nextTier: 'Vàng I', tierProgress: .79, matches: 16, wins: 11, streak: 4, eloFrom: 1338, joined: '03/2024');

  /// Elo 30 ngày (y trong viewBox 0..140; 30 = 1.420, 118 = 1.338).
  static const eloPath = <double>[118, 110, 122, 98, 102, 86, 94, 66, 74, 46, 30];

  static const badges = <ProfileBadge>[
    ProfileBadge(title: 'Chuỗi 4 trận', sub: 'đang giữ', icon: 'fire', colors: [0xFFFF7A6E, 0xFFFF5A4E], fg: 0xFFFFFFFF, back: 'Thắng {h} liên tiếp. Thắng thêm 1 trận để lên “Chuỗi 5”.', highlight: '4 trận xếp hạng', backIcon: 0xFFFF5A4E),
    ProfileBadge(title: '16 trận/tháng', sub: 'tháng 11', icon: 'calendar', colors: [0xFF4D7DFF, 0xFF1E5BFF], fg: 0xFFFFFFFF, back: 'Chơi {h} trong tháng 11. Chăm nhất nhì CLB!', highlight: '16 trận', backIcon: 0xFF6B95FF),
    ProfileBadge(title: 'Smash đầu tiên', sub: '03/2024', icon: 'bolt', colors: [0xFFE6FF7A, 0xFFB8E62E], fg: 0xFF0B1026, back: 'Ghi điểm đầu tiên bằng cú {h} trong trận xếp hạng tại Smashers Q7.', highlight: 'smash', backIcon: 0xFFD4FF3A),
    ProfileBadge(title: 'Lên hạng Vàng', sub: '08/2026', icon: 'premium', colors: [0xFFFFD66B, 0xFFFFB800], fg: 0xFF5C3D00, back: 'Vượt mốc {h} và vào hạng Vàng III.', highlight: '1.300 Elo', backIcon: 0xFFFFC83D),
    ProfileBadge(title: 'Trọng tài CLB', sub: 'Ban chuyên môn', icon: 'whistle', colors: [0xFF232B52, 0xFF0B1026], fg: 0xFFD4FF3A, back: 'Được giao quyền {h} cho các buổi của Smashers Q7.', highlight: 'ghép cặp & ghi tỉ số', backIcon: 0xFFD4FF3A),
    ProfileBadge(title: 'Bạch Kim', sub: 'còn 80 Elo', icon: 'lock', colors: [0xFFEEF0F6, 0xFFE4E7F0], fg: 0xFF9AA0B8, back: 'Đạt {h} để mở khoá. Bạn còn 80 Elo nữa.', highlight: '1.500 Elo', backIcon: 0x80FFFFFF, locked: true),
  ];

  // Account (CANON "Đăng nhập, onboarding và tài khoản")
  static const phoneMasked = '+84 912 ••• 386';
  static const emailMasked = 'kiet•••@gmail.com';
  static const displayName = 'Kiệt Smash';
  static const birthday = '12/04/1996';
  static const racket = 'Yonex Astrox 88D Pro';
}

final myStatsProvider = Provider<MyStats>((_) => ProfileMock.stats);
final myBadgesProvider = Provider<List<ProfileBadge>>((_) => ProfileMock.badges);
