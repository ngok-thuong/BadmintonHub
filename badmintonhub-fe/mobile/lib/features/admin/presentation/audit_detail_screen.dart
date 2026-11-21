// Chi tiết bản ghi audit — mirrors prototype/pages/admin/audit-detail.html (CANON #AUD-88219).
// Diff trước/sau, xác thực & thiết bị, chuỗi hash phối cảnh 3D, "Xác minh toàn vẹn" kiểm tra từng khối.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/ui/ui.dart';
import '../../club/presentation/widgets/club_controls.dart';
import '../data/admin_mock.dart';
import 'widgets/admin_hash_chain.dart';

class AuditDetailScreen extends ConsumerStatefulWidget {
  const AuditDetailScreen({super.key, required this.id, required this.aid});
  final String id;
  final String aid;
  @override
  ConsumerState<AuditDetailScreen> createState() => _AuditDetailScreenState();
}

enum _V { idle, busy, done }

class _AuditDetailScreenState extends ConsumerState<AuditDetailScreen> {
  late List<BlockCheck> _checks;
  _V _v = _V.idle;
  String _msg = 'Sửa bất kỳ bản ghi nào cũng làm hash không khớp với khối sau và bị phát hiện.';
  final _timers = <Timer>[];
  final _chainKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _checks = List.filled(ref.read(hashChainProvider).where((b) => !b.pendingNext).length, BlockCheck.idle);
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  void _at(int ms, VoidCallback f) => _timers.add(
    Timer(Duration(milliseconds: ms), () {
      if (mounted) setState(f);
    }),
  );

  void _verify() {
    if (_v == _V.busy) return;
    final blocks = ref.read(hashChainProvider).where((b) => !b.pendingNext).toList();
    setState(() {
      _v = _V.busy;
      _checks = List.filled(blocks.length, BlockCheck.idle);
    });
    final ctx = _chainKey.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .4, duration: 500.ms, curve: AppMotion.easeOut);
    for (var i = 0; i < blocks.length; i++) {
      _at(400 + i * 750, () {
        _checks[i] = BlockCheck.checking;
        _msg = 'Tính lại hash khối ${blocks[i].id} và so với khối sau…';
      });
      _at(400 + i * 750 + 600, () {
        HapticFeedback.selectionClick();
        _checks[i] = BlockCheck.ok;
      });
    }
    _at(400 + blocks.length * 750 + 300, () {
      _v = _V.done;
      _msg = '';
      showRallyToast(context, 'Chuỗi nhật ký toàn vẹn · ${blocks.length}/${blocks.length} khối khớp', icon: Symbols.verified_rounded);
    });
  }

  @override
  Widget build(BuildContext context) {
    final chain = ref.watch(hashChainProvider);
    final total = chain.where((b) => !b.pendingNext).length;
    final sections = <Widget>[
      _summary(),
      _diff(),
      _auth(),
      _chainCard(chain, total),
      RallyCard(
        tone: CardTone.soft,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Symbols.privacy_tip_rounded, color: AppColors.court600),
            const SizedBox(width: 12),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700),
                  children: const [
                    TextSpan(text: 'Nhật ký chỉ lưu thiết bị và IP đã che, '),
                    TextSpan(
                      text: 'không lưu vị trí GPS',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: '. Thành viên thường xem được bản rút gọn, không thấy IP.'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ];
    return Scaffold(
      appBar: RallyAppBar(
        kicker: 'Nhật ký bảo mật',
        title: 'Bản ghi #AUD-88219',
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/audit'),
        actions: [
          RallyIconButton(
            icon: Symbols.ios_share_rounded,
            tooltip: 'Chia sẻ',
            onPressed: () => showRallyToast(context, 'Đã sao chép link bản ghi #AUD-88219', icon: Symbols.link_rounded),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        children: [
          // `.btn.flex-1` never shrinks below its content (nowrap) → natural width, the ink CTA takes the rest.
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 116),
            child: RallyButton(
              label: 'Tải PDF',
              icon: Symbols.picture_as_pdf_rounded,
              variant: ButtonVariant.ghost,
              onPressed: () => showRallyToast(context, 'Đang tạo PDF bản ghi #AUD-88219 có chữ ký của server', icon: Symbols.picture_as_pdf_rounded),
            ),
          ),
          Expanded(
            flex: 2,
            // `.btn.btn-ink` with a lime `verified` icon → spinning `progress_activity` → filled lime `check_circle`.
            child: Semantics(
              button: true,
              child: PressScale(
                scale: .965,
                onTap: _v == _V.busy ? null : _verify,
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.ink900, borderRadius: BorderRadius.circular(AppRadius.button)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedSwitcher(
                        duration: AppMotion.fast,
                        child: switch (_v) {
                          _V.idle => const Icon(Symbols.verified_rounded, key: ValueKey('i'), size: 24, color: AppColors.lime400),
                          _V.busy => const Icon(Symbols.progress_activity_rounded, key: ValueKey('b'), size: 24, color: Colors.white).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms),
                          _V.done => const Icon(Symbols.check_circle_rounded, key: ValueKey('d'), size: 24, fill: 1, color: AppColors.lime400),
                        },
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          switch (_v) {
                            _V.idle => 'Xác minh toàn vẹn',
                            _V.busy => 'Đang kiểm tra…',
                            _V.done => 'Đã xác minh',
                          },
                          overflow: TextOverflow.ellipsis,
                          style: AppText.button.copyWith(color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (var i = 0; i < sections.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 16),
              child: sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .05, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
            ),
        ],
      ),
    );
  }

  Widget _person(String ini, int tint, String name, String role) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: AppColors.surfaceSoft, borderRadius: BorderRadius.circular(AppRadius.soft)),
    child: Row(
      children: [
        RallyAvatar(initials: ini, tint: tint, size: AvatarSize.sm),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(role, style: AppText.small.copyWith(fontSize: 11)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _summary() => RallyCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            ClubChip(label: 'Đổi hạn mức', icon: Symbols.admin_panel_settings_rounded, tone: ChipTone.ink),
            ClubChip(
              label: 'Đã ghi · không thể sửa',
              tone: ChipTone.limeSoft,
              leading: Icon(Symbols.lock_rounded, size: 14, fill: 1, color: AppColors.limeText),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Nâng hạn mức duyệt chi của Lan Ngọc', style: AppText.h2),
        const SizedBox(height: 4),
        Row(
          children: [
            const Icon(Symbols.schedule_rounded, size: 14, color: AppColors.court600),
            const SizedBox(width: 4),
            Text(
              '10:24:18',
              style: AppText.num(12, weight: FontWeight.w500, color: AppColors.muted),
            ),
            Flexible(
              child: Text(' · ${fmtWeekday(Canon.today)}, ${fmtDateFull(Canon.today)} (GMT+7)', style: AppText.small, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: _person('MH', 0, 'Minh Hoàng', 'Chủ nhiệm')),
            Container(
              width: 32,
              height: 32,
              margin: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(color: AppColors.court100, shape: BoxShape.circle),
              child: const Icon(Symbols.arrow_forward_rounded, size: 18, color: AppColors.court600),
            ).animate(onPlay: (c) => c.repeat(reverse: true)).moveX(begin: -2, end: 2, duration: 900.ms, curve: Curves.easeInOut),
            Expanded(child: _person('LN', 4, 'Lan Ngọc', 'Thủ quỹ')),
          ],
        ),
      ],
    ),
  );

  Widget _diff() {
    Widget col({required bool after}) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: after ? AppColors.lime100 : AppColors.coral100,
        borderRadius: BorderRadius.circular(16),
        border: after ? Border.all(color: AppColors.lime500, width: 1.5) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(after ? Symbols.add_circle_rounded : Symbols.remove_circle_rounded, size: 14, color: after ? const Color(0xFF3F5600) : const Color(0xFFB42318)),
              const SizedBox(width: 4),
              Text(after ? 'SAU' : 'TRƯỚC', style: AppText.micro.copyWith(color: after ? const Color(0xFF3F5600) : const Color(0xFFB42318), letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 4),
          after
              ? TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1000000, end: 2000000),
                  duration: 1400.ms,
                  curve: Curves.easeOutQuart,
                  builder: (_, v, _) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(fmtMoney(v), style: AppText.num(22, color: const Color(0xFF3F5600))),
                  ),
                )
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '1.000.000 ₫',
                    style: AppText.num(22, color: const Color(0xFFB42318)).copyWith(decoration: TextDecoration.lineThrough, decorationThickness: 2, decorationColor: const Color(0x8CE0392D)),
                  ),
                ),
          const SizedBox(height: 2),
          Text(
            after ? 'áp dụng ngay lúc 10:24' : 'hạn mức tự duyệt / khoản',
            style: AppText.small.copyWith(fontSize: 11, color: (after ? const Color(0xFF3F5600) : const Color(0xFFB42318)).withValues(alpha: .75)),
          ),
        ],
      ),
    );
    Widget code(String sign, String text, Color bg, Color fg) => Container(
      color: bg,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 14,
            child: Text(
              sign,
              style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: AppText.num(12, weight: FontWeight.w500, color: fg, height: 20 / 12),
            ),
          ),
        ],
      ),
    );
    return RallyCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(
            title: 'Trước và sau',
            icon: Symbols.difference_rounded,
            trailing: ClubChip(label: '+1.000.000 ₫', tone: ChipTone.limeSoft),
          ),
          Row(
            children: [
              Expanded(child: col(after: false)),
              const SizedBox(width: 8),
              Expanded(child: col(after: true)),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: 'Chi tiết thay đổi',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Column(
                children: [
                  code('', 'member: lan_ngoc · role: thu_quy', AppColors.ink50, AppColors.muted),
                  code('−', 'approval_limit: 1.000.000', AppColors.coral100, const Color(0xFFB42318)),
                  code('+', 'approval_limit: 2.000.000', AppColors.lime100, const Color(0xFF3F5600)),
                  code('', 'co_sign_from: 2.000.000 (không đổi)', AppColors.ink50, AppColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Lan Ngọc tự duyệt được khoản dưới 2.000.000 ₫. Khoản từ 2.000.000 ₫ vẫn cần thêm Chủ nhiệm duyệt.',
            style: AppText.body.copyWith(fontSize: 12.5, height: 1.55, color: AppColors.ink700),
          ),
        ],
      ),
    );
  }

  Widget _auth() {
    Widget row(Widget icon, String k, Widget v, Widget trail, {bool divider = true}) => Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(k, style: AppText.small),
                v,
              ],
            ),
          ),
          trail,
        ],
      ),
    );
    final strong = AppText.bodyStrong.copyWith(fontWeight: FontWeight.w700);
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          row(
            const IconTile(icon: Symbols.face_rounded, bg: AppColors.lime100, fg: AppColors.limeText),
            'Phương thức xác thực',
            Text('FaceID + OTP qua Zalo', style: strong),
            const ClubChip(
              label: 'Hợp lệ',
              tone: ChipTone.limeSoft,
              leading: Icon(Symbols.check_circle_rounded, size: 14, fill: 1, color: AppColors.limeText),
            ),
            divider: false,
          ),
          row(
            const IconTile(icon: Symbols.phone_iphone_rounded, bg: AppColors.court100, fg: AppColors.court600),
            'Thiết bị',
            Text('iPhone 15 · SmashClub iOS', style: strong),
            const ClubChip(label: 'Tin cậy'),
          ),
          row(const IconTile(icon: Symbols.lan_rounded, bg: AppColors.ink100, fg: AppColors.ink700), 'Địa chỉ IP', Text('113.161.xx.xx', style: AppText.num(14)), Text('đã che', style: AppText.small)),
        ],
      ),
    );
  }

  Widget _chainCard(List<HashBlock> chain, int total) {
    final chip = switch (_v) {
      _V.idle => const ClubChip(key: ValueKey('i'), label: 'Chưa kiểm tra', icon: Symbols.hourglass_empty_rounded, tone: ChipTone.glass),
      _V.busy => const ClubChip(key: ValueKey('b'), label: 'Đang kiểm tra', icon: Symbols.progress_activity_rounded, tone: ChipTone.glass),
      _V.done => const ClubChip(key: ValueKey('d'), label: 'Toàn vẹn', icon: Symbols.verified_rounded, tone: ChipTone.lime),
    };
    Widget kv(String k, Widget v) => Row(
      children: [
        Expanded(
          child: Text(k, style: AppText.small.copyWith(color: Colors.white60)),
        ),
        v,
      ],
    );
    return KeyedSubtree(
      key: _chainKey,
      child: RallyHeroCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('CHUỖI HASH', style: AppText.micro.copyWith(color: AppColors.lime400)),
                      Text('Bản ghi nối với bản ghi trước', style: AppText.h3.copyWith(color: Colors.white)),
                    ],
                  ),
                ),
                AnimatedSwitcher(
                  duration: AppMotion.base,
                  transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                  child: chip,
                ),
              ],
            ),
            AdminHashChain(blocks: chain, states: _checks),
            GlassPanel(
              child: Column(
                children: [
                  kv(
                    'Hash bản ghi',
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(const ClipboardData(text: '9f2c…a71e'));
                        showRallyToast(context, 'Đã sao chép hash 9f2c…a71e', icon: Symbols.content_copy_rounded);
                      },
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('9f2c…a71e', style: AppText.num(12, color: AppColors.lime400)),
                          const SizedBox(width: 4),
                          const Icon(Symbols.content_copy_rounded, size: 14, color: AppColors.lime400),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  kv('Hash bản ghi trước', Text('4be0…19c2', style: AppText.num(12, color: Colors.white))),
                  const SizedBox(height: 8),
                  kv('Thuật toán', Text('SHA-256', style: AppText.num(12, color: Colors.white))),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _v == _V.done
                  ? Text.rich(
                      key: const ValueKey('ok'),
                      TextSpan(
                        style: AppText.small.copyWith(color: Colors.white60),
                        children: [
                          TextSpan(
                            text: '$total/$total khối khớp hash.',
                            style: AppText.smallStrong.copyWith(color: AppColors.lime400),
                          ),
                          const TextSpan(text: ' Bản ghi #AUD-88219 chưa từng bị sửa.'),
                        ],
                      ),
                    )
                  : Text(
                      _msg,
                      key: ValueKey(_msg),
                      style: AppText.small.copyWith(color: Colors.white60),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
