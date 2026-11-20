// Sửa hồ sơ — mirrors prototype/pages/profile/profile-edit.html (route /me/edit).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/profile_mock.dart';

class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  late final _name = TextEditingController(text: ref.read(meProvider).name);
  final _nick = TextEditingController(text: ProfileMock.displayName);
  final _bio = TextEditingController(text: 'Đánh đôi nam, thích lên lưới. Tối T3 và T5 ở Sân Tân Phong, Q7.');
  final _dob = TextEditingController(text: ProfileMock.birthday);
  final _racket = TextEditingController(text: ProfileMock.racket);
  String _gender = 'Nam';
  String _hand = 'right';
  final _events = <String>{'Đôi nam', 'Đôi nam nữ'};
  final _areas = <String>{'Quận 7'};
  bool _phoneVisible = false;

  @override
  void dispose() {
    for (final c in [_name, _nick, _bio, _dob, _racket]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      showRallyToast(context, 'Họ và tên cần ít nhất 2 ký tự', icon: Symbols.error_rounded);
      return;
    }
    showRallyToast(context, 'Đã lưu hồ sơ', icon: Symbols.save_rounded);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    context.canPop() ? context.pop() : context.go('/me');
  }

  Widget _label(String text, {Widget? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [Expanded(child: Text(text, style: AppText.label)), ?hint]),
      );

  Widget _counter(TextEditingController c, int max) => ValueListenableBuilder(
        valueListenable: c,
        builder: (_, v, _) => Text('${v.text.characters.length}/$max', style: AppText.num(12, weight: FontWeight.w500, color: v.text.length >= max * .9 ? AppColors.coral600 : AppColors.muted)),
      );

  static Widget? _noCounter(BuildContext _, {required int currentLength, required bool isFocused, required int? maxLength}) => null;

  Widget _cardHeader(IconData icon, Color bg, Color fg, String title, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          IconTile(icon: icon, bg: bg, fg: fg, size: 32),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: AppText.section.copyWith(fontSize: 16))),
          ?trailing,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    void photo() => showRallyToast(context, 'Chọn ảnh từ thư viện hoặc chụp mới', icon: Symbols.photo_camera_rounded);
    final sections = <Widget>[
      Column(children: [
        const SizedBox(height: 8),
        Stack(clipBehavior: Clip.none, children: [
          RallyAvatar(initials: me.initials, me: true, size: AvatarSize.xl),
          Positioned(
            right: -2,
            bottom: -2,
            child: Semantics(
              button: true,
              label: 'Đổi ảnh đại diện',
              child: GestureDetector(
                onTap: photo,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: AppColors.court600, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 3), boxShadow: AppShadows.court),
                  child: const Icon(Symbols.photo_camera_rounded, size: 18, color: Colors.white),
                ),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        GestureDetector(
          onTap: photo,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Symbols.cached_rounded, size: 18, color: AppColors.court600),
            const SizedBox(width: 4),
            Text('Đổi ảnh đại diện', style: AppText.label.copyWith(fontSize: 13.5, color: AppColors.court600)),
          ]),
        ),
      ]),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.badge_rounded, AppColors.court100, AppColors.court600, 'Thông tin cá nhân', trailing: const RallyChip(label: 'Bắt buộc *')),
          _label('Họ và tên *'),
          ValueListenableBuilder(
            valueListenable: _name,
            builder: (_, v, _) {
              final ok = v.text.trim().length >= 2;
              return TextField(
                controller: _name,
                maxLength: 40,
                buildCounter: _noCounter,
                style: AppText.bodyStrong,
                decoration: InputDecoration(suffixIcon: Icon(ok ? Symbols.check_circle_rounded : Symbols.error_rounded, fill: 1, size: 20, color: ok ? const Color(0xFF22C55E) : AppColors.coral500)),
              );
            },
          ),
          const SizedBox(height: 16),
          _label('Tên hiển thị', hint: _counter(_nick, 20)),
          TextField(controller: _nick, maxLength: 20, buildCounter: _noCounter, style: AppText.bodyStrong),
          const SizedBox(height: 16),
          _label('Giới thiệu ngắn', hint: _counter(_bio, 150)),
          TextField(controller: _bio, maxLength: 150, buildCounter: _noCounter, minLines: 3, maxLines: 4, style: AppText.body),
          const SizedBox(height: 16),
          _label('Ngày sinh'),
          TextField(controller: _dob, keyboardType: TextInputType.datetime, style: AppText.num(14), decoration: const InputDecoration(prefixIcon: Icon(Symbols.calendar_today_rounded, size: 18, color: AppColors.court600))),
          const SizedBox(height: 16),
          _label('Giới tính'),
          RallySegmented<String>(segments: const {'Nam': 'Nam', 'Nữ': 'Nữ', 'Khác': 'Khác'}, value: _gender, onChanged: (v) => setState(() => _gender = v)),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.sports_tennis_rounded, AppColors.lime100, AppColors.limeText, 'Hồ sơ chơi cầu'),
          Semantics(
            label: 'Elo chỉ đọc',
            child: RallyCard(
              tone: CardTone.soft,
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const IconTile(icon: Symbols.lock_rounded, bg: Colors.white, fg: AppColors.ink700, size: 44, filled: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('ELO XẾP HẠNG · CHỈ ĐỌC', style: AppText.micro.copyWith(color: AppColors.court600, letterSpacing: .8)),
                    const SizedBox(height: 2),
                    Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(fmtElo(me.elo!), style: AppText.num(24, height: 28 / 24)),
                      RallyChip(label: me.tier, icon: Symbols.military_tech_rounded, tone: ChipTone.gold),
                      const RallyChip(label: '+18 hôm qua', tone: ChipTone.limeSoft),
                    ]),
                    const SizedBox(height: 2),
                    Text('Elo chỉ tự cập nhật sau trận xếp hạng, không sửa tay được.', style: AppText.small.copyWith(fontSize: 11.5)),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          _label('Tay thuận'),
          RallySegmented<String>(segments: const {'right': '✋ Tay phải', 'left': '🤚 Tay trái'}, value: _hand, onChanged: (v) => setState(() => _hand = v)),
          const SizedBox(height: 16),
          _label('Nội dung thi đấu', hint: Text('chọn nhiều', style: AppText.small)),
          _multi(const ['Đơn nam', 'Đôi nam', 'Đơn nữ', 'Đôi nữ', 'Đôi nam nữ'], _events, Symbols.check_rounded),
          const SizedBox(height: 16),
          _label('Khu vực chơi thường xuyên', hint: Text('chọn nhiều', style: AppText.small)),
          _multi(const ['Quận 7', 'Tân Bình', 'Phú Nhuận', 'Quận 10', 'TP. Thủ Đức'], _areas, Symbols.location_on_rounded),
          const SizedBox(height: 16),
          _label('Vợt chính đang dùng', hint: _counter(_racket, 40)),
          TextField(controller: _racket, maxLength: 40, buildCounter: _noCounter, style: AppText.bodyStrong, decoration: const InputDecoration(prefixIcon: Icon(Symbols.sports_tennis_rounded, size: 18, color: AppColors.court600))),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.shield_person_rounded, AppColors.ink100, AppColors.ink700, 'Liên hệ & quyền riêng tư'),
          _label('Số điện thoại'),
          _readOnly(
            Row(children: [
              const Icon(Symbols.smartphone_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 8),
              Text(ProfileMock.phoneMasked, style: AppText.num(14, weight: FontWeight.w600)),
            ]),
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(color: const Color(0xFFE0F7F1), borderRadius: BorderRadius.circular(99)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: Color(0xFF0E8C6B)),
                const SizedBox(width: 4),
                Text('Đã xác thực', style: AppText.smallStrong.copyWith(fontSize: 11.5, color: const Color(0xFF0E8C6B))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          _label('Email liên lạc'),
          _readOnly(
            Row(children: [
              const Icon(Symbols.mail_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 8),
              Flexible(child: Text(ProfileMock.emailMasked, style: AppText.bodyStrong, overflow: TextOverflow.ellipsis)),
            ]),
            GestureDetector(
              onTap: () => showRallyToast(context, 'Đã gửi email xác minh tới ${ProfileMock.emailMasked}', icon: Symbols.mail_rounded),
              child: Text('Xác minh', style: AppText.label.copyWith(color: AppColors.court600)),
            ),
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            padding: const EdgeInsets.all(14),
            onTap: () => setState(() => _phoneVisible = !_phoneVisible),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hiện SĐT cho thành viên CLB', style: AppText.label.copyWith(fontSize: 13.5)),
                  const SizedBox(height: 2),
                  Text(
                    _phoneVisible ? 'Đang bật: thành viên CLB Smashers Q7 thấy số của bạn.' : 'Đang tắt: chỉ ban quản trị CLB Smashers Q7 thấy số của bạn.',
                    style: AppText.small,
                  ),
                ]),
              ),
              Switch.adaptive(value: _phoneVisible, onChanged: (v) => setState(() => _phoneVisible = v)),
            ]),
          ),
        ]),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: 'Cá nhân',
        title: 'Sửa hồ sơ',
        showBack: true,
        actions: [TextButton(onPressed: _save, child: Text('Lưu', style: AppText.label.copyWith(fontWeight: FontWeight.w800, color: AppColors.court600)))],
      ),
      bottomBar: ActionBar(children: [Expanded(child: RallyButton(label: 'Lưu thay đổi', icon: Symbols.save_rounded, size: ButtonSize.lg, onPressed: _save))]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _multi(List<String> options, Set<String> selected, IconData icon) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          RallyChoiceChip(
            label: o,
            icon: icon,
            selected: selected.contains(o),
            onTap: () => setState(() => selected.contains(o) ? selected.remove(o) : selected.add(o)),
          ),
      ]);

  Widget _readOnly(Widget left, Widget right) => Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: AppColors.ink50, borderRadius: BorderRadius.circular(AppRadius.button), border: Border.all(color: AppColors.line, width: 1.5)),
        child: Row(children: [Expanded(child: left), right]),
      );
}
