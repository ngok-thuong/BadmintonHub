// Mock data for the J0 onboarding screens (profile setup, join club). Swap for API-backed providers later.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';

class SkillLevel {
  const SkillLevel({required this.title, required this.desc, required this.elo, required this.icon});
  final String title, desc;
  final int elo;
  final IconData icon;
}

class TimeSlot {
  const TimeSlot({required this.title, required this.sub, required this.icon});
  final String title, sub;
  final IconData icon;
}

class SuggestedClub {
  const SuggestedClub({required this.code, required this.monogram, required this.name, required this.members, required this.schedule, required this.color, this.verified = false});
  final String code, monogram, name, schedule;
  final int members;
  final Color color;
  final bool verified;
}

abstract final class OnboardingMock {
  static const levels = <SkillLevel>[
    SkillLevel(title: 'Mới chơi', desc: 'Nắm luật, đánh nhẹ nhàng', elo: 1000, icon: Symbols.sports_tennis_rounded),
    SkillLevel(title: 'Phong trào', desc: 'Đánh đều, di chuyển ổn', elo: 1200, icon: Symbols.military_tech_rounded),
    SkillLevel(title: 'Khá', desc: 'Có chiến thuật, phản xạ tốt', elo: 1350, icon: Symbols.verified_rounded),
    SkillLevel(title: 'Thi đấu', desc: 'Từng đánh giải, bán chuyên', elo: 1500, icon: Symbols.local_fire_department_rounded),
  ];
  static const defaultLevel = 2;

  static const formats = ['Đơn nam', 'Đôi nam', 'Đôi nam nữ', 'Đơn nữ', 'Đôi nữ'];
  static const defaultFormats = {'Đôi nam', 'Đôi nam nữ'};

  static const areas = ['Quận 7', 'Tân Bình', 'Phú Nhuận', 'Quận 10', 'Thủ Đức'];
  static const defaultAreas = {'Quận 7'};

  static const slots = <TimeSlot>[
    TimeSlot(title: 'Sáng sớm', sub: '05:30 – 07:30', icon: Symbols.wb_twilight_rounded),
    TimeSlot(title: 'Trưa', sub: '11:30 – 13:30', icon: Symbols.wb_sunny_rounded),
    TimeSlot(title: 'Buổi tối', sub: '18:00 – 22:00', icon: Symbols.dark_mode_rounded),
    TimeSlot(title: 'Cuối tuần', sub: 'T7 & CN', icon: Symbols.weekend_rounded),
  ];
  static const defaultSlots = {'Buổi tối', 'Cuối tuần'};

  static const suggestedClubs = <SuggestedClub>[
    SuggestedClub(code: 'TDCLUB', monogram: 'TĐC', name: 'Badminton Thủ Đức Club', members: 42, schedule: 'T3 · T5 · CN', color: Color(0xFF0E8C6B), verified: true),
    SuggestedClub(code: 'VPTRUA', monogram: 'VP', name: 'Kèo Trưa Văn Phòng Q1', members: 28, schedule: 'Trưa T2 – T6', color: Color(0xFF1E5BFF)),
  ];
}

final skillLevelsProvider = Provider<List<SkillLevel>>((_) => OnboardingMock.levels);
final timeSlotsProvider = Provider<List<TimeSlot>>((_) => OnboardingMock.slots);
final suggestedClubsProvider = Provider<List<SuggestedClub>>((_) => OnboardingMock.suggestedClubs);
