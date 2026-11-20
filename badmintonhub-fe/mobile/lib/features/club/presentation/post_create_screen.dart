// Tạo bài viết — mirrors prototype/pages/club/post-create.html.
// Loại bài (gợi ý + placeholder đổi theo loại) · nội dung + hashtag + đếm ký tự + lưu nháp · video upload giả lập ·
// gắn trận / sân / bạn bè (sheet) · tuỳ chọn thông báo, bình luận · Đăng (chặn bài rỗng: rung + toast).
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/mock/canon.dart';
import '../../../core/mock/providers.dart';
import '../../../core/ui/ui.dart';
import '../data/feed_mock.dart';
import 'widgets/feed_media_zone.dart';
import 'widgets/feed_parts.dart';

class PostCreateScreen extends ConsumerStatefulWidget {
  const PostCreateScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PostCreateScreen> createState() => _PostCreateScreenState();
}

class _PostCreateScreenState extends ConsumerState<PostCreateScreen> {
  final _text = TextEditingController(text: feedDraftText);
  FeedPostType _type = FeedPostType.moment;
  bool _publicAudience = false;
  bool _saving = false;
  Timer? _saveT;
  int? _match = 0;
  VenueSummary? _venue;
  final _tagged = <String>{'MQ'};
  bool _notify = false;
  bool _allowComments = true;
  int _shake = 0;
  final _tagPops = <String, int>{};
  bool _autoVideo = false;
  bool _init = false;

  static const _typeIcons = {
    FeedPostType.moment: Symbols.photo_camera_rounded,
    FeedPostType.notice: Symbols.campaign_rounded,
    FeedPostType.find: Symbols.person_search_rounded,
    FeedPostType.qa: Symbols.help_rounded,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final q = GoRouterState.of(context).uri.queryParameters;
    _type = FeedPostTypeX.parse(q['type']) ?? FeedPostType.moment;
    _autoVideo = q['video'] == '1';
    if (q['sheet'] == 'match') WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _openMatchSheet() : null);
  }

  @override
  void dispose() {
    _saveT?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _onEdited() {
    setState(() => _saving = true);
    _saveT?.cancel();
    _saveT = Timer(700.ms, () => mounted ? setState(() => _saving = false) : null);
  }

  void _addTag(String tag) {
    if (!_text.text.contains(tag)) {
      _text.text = '${_text.text.trimRight()} $tag';
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
      _onEdited();
    }
    setState(() => _tagPops[tag] = (_tagPops[tag] ?? 0) + 1);
  }

  void _post() {
    if (_text.text.trim().isEmpty) {
      setState(() => _shake++);
      showRallyToast(context, 'Viết vài dòng trước khi đăng nhé', icon: Symbols.edit_rounded);
      return;
    }
    showRallyToast(context, 'Đã đăng lên Bảng tin ${Canon.smashers.name}', icon: Symbols.send_rounded);
    context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed');
  }

  // ───────────── Sheets ─────────────

  void _openAudienceSheet() => showRallySheet<void>(
        context,
        title: 'Ai xem được bài này?',
        subtitle: 'Bài luôn thuộc về một CLB. Bạn chọn phạm vi hiển thị.',
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            Widget option(bool public, IconData icon, String title, String sub) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SheetOption(
                    icon: icon,
                    title: title,
                    subtitle: sub,
                    selected: _publicAudience == public,
                    onTap: () {
                      setState(() => _publicAudience = public);
                      setSheet(() {});
                    },
                  ),
                );
            return Column(children: [
              option(false, Symbols.groups_rounded, 'Thành viên CLB', '${Canon.smashers.members} người trong Smashers Q7'),
              option(true, Symbols.public_rounded, 'Công khai', 'Hiện cả ở Khám phá cho người ngoài CLB'),
              const SizedBox(height: 6),
              RallyButton(label: 'Xong', expand: true, variant: ButtonVariant.ink, onPressed: () => Navigator.pop(ctx)),
            ]);
          },
        ),
      );

  void _openMatchSheet() => showRallySheet<void>(
        context,
        title: 'Gắn trận đấu',
        subtitle: 'Trận xếp hạng đã xác nhận của bạn',
        child: Builder(
          builder: (ctx) => Column(children: [
            for (var i = 0; i < feedMatchOptions.length; i++)
              RallyListRow(
                divider: i > 0,
                leading: IconTile(
                  icon: feedMatchOptions[i].eloDelta > 0 ? Symbols.emoji_events_rounded : Symbols.sports_tennis_rounded,
                  bg: feedMatchOptions[i].eloDelta > 0 ? AppColors.lime100 : AppColors.coral100,
                  fg: feedMatchOptions[i].eloDelta > 0 ? AppColors.limeText : AppColors.coral600,
                ),
                title: feedMatchOptions[i].title,
                subtitle: '${feedMatchOptions[i].when} · ${fmtSigned(feedMatchOptions[i].eloDelta)} Elo',
                trailing: Icon(_match == i ? Symbols.check_circle_rounded : Symbols.add_circle_rounded, fill: _match == i ? 1 : 0, color: AppColors.court600),
                onTap: () {
                  setState(() => _match = i);
                  Navigator.pop(ctx);
                },
              ),
          ]),
        ),
      );

  void _openVenueSheet() {
    final venues = ref.read(venuesProvider);
    showRallySheet<void>(
      context,
      title: 'Gắn sân',
      subtitle: 'Gần bạn nhất',
      child: Builder(
        builder: (ctx) => Column(children: [
          for (final (i, v) in ([...venues]..sort((a, b) => a.distanceKm.compareTo(b.distanceKm))).indexed)
            RallyListRow(
              divider: i > 0,
              leading: const IconTile(icon: Symbols.stadium_rounded, bg: AppColors.court100, fg: AppColors.court600),
              title: v.name,
              subtitle: '${v.address} · ${v.distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km',
              trailing: _venue?.id == v.id ? const Icon(Symbols.check_circle_rounded, fill: 1, color: AppColors.court600) : null,
              onTap: () {
                setState(() => _venue = v);
                Navigator.pop(ctx);
              },
            ),
        ]),
      ),
    );
  }

  void _openFriendSheet() {
    var query = '';
    showRallySheet<void>(
      context,
      title: 'Gắn bạn bè',
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          final list = feedTaggableIds.map(Canon.byId).where((p) => p.name.toLowerCase().contains(query.toLowerCase())).toList();
          return Column(children: [
            TextField(
              onChanged: (v) => setSheet(() => query = v),
              decoration: InputDecoration(
                hintText: 'Tìm thành viên CLB',
                prefixIcon: const Icon(Symbols.search_rounded, color: AppColors.muted),
                filled: true,
                fillColor: AppColors.ink100,
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 6),
            for (final (i, p) in list.indexed)
              RallyListRow(
                divider: i > 0,
                leading: RallyAvatar(initials: p.initials, tint: p.tint),
                title: p.name,
                subtitle: '${p.tier} · ${fmtElo(p.elo ?? 0)}',
                trailing: Checkbox.adaptive(
                  value: _tagged.contains(p.id),
                  activeColor: AppColors.court600,
                  onChanged: (_) {
                    setState(() => _tagged.contains(p.id) ? _tagged.remove(p.id) : _tagged.add(p.id));
                    setSheet(() {});
                  },
                ),
                onTap: () {
                  setState(() => _tagged.contains(p.id) ? _tagged.remove(p.id) : _tagged.add(p.id));
                  setSheet(() {});
                },
              ),
            if (list.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text('Không tìm thấy thành viên', style: AppText.small)),
            const SizedBox(height: 10),
            RallyButton(label: 'Gắn ${_tagged.length} người', expand: true, onPressed: () => Navigator.pop(ctx)),
          ]);
        },
      ),
    );
  }

  // ───────────── Build ─────────────

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(meProvider);
    final sections = <Widget>[
      _author(me),
      _typePicker(),
      _editor(),
      _media(),
      _attachments(),
      _options(),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: 'Tạo bài viết',
        showBack: true,
        onBack: () => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _saving
                  ? const RallyChip(key: ValueKey('saving'), label: 'Đang lưu…', icon: Symbols.progress_activity_rounded)
                  : const RallyChip(key: ValueKey('saved'), label: 'Đã lưu nháp', icon: Symbols.cloud_done_rounded, tone: ChipTone.limeSoft),
            ),
          ),
        ],
      ),
      bottomBar: ActionBar(children: [Expanded(child: RallyButton(label: 'Đăng', icon: Symbols.send_rounded, size: ButtonSize.lg, onPressed: _post))]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _author(Player me) => Row(children: [
        RallyAvatar(initials: me.initials, me: true, size: AvatarSize.lg),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Text(me.name, style: AppText.h3), const SizedBox(width: 6), FeedRoleChip(me.tier, tone: ChipTone.gold)]),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _openAudienceSheet,
              child: Container(
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(_publicAudience ? Symbols.public_rounded : Symbols.groups_rounded, size: 16, color: AppColors.court700),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(_publicAudience ? 'Công khai trong Khám phá' : 'Thành viên ${Canon.smashers.name}',
                        overflow: TextOverflow.ellipsis, style: AppText.smallStrong.copyWith(color: AppColors.court700)),
                  ),
                  const Icon(Symbols.expand_more_rounded, size: 18, color: AppColors.court700),
                ]),
              ),
            ),
          ]),
        ),
      ]);

  Widget _typePicker() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('LOẠI BÀI', style: AppText.micro),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in FeedPostType.values)
            RallyChoiceChip(label: t.label, icon: _typeIcons[t], selected: _type == t, onTap: () => setState(() => _type = t)),
        ]),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Symbols.lightbulb_rounded, size: 17, color: AppColors.gold600, fill: 1),
          const SizedBox(width: 6),
          Expanded(
            child: Text(_type.hint, key: ValueKey(_type), style: AppText.small.copyWith(fontSize: 12.5, height: 1.4))
                .animate(key: ValueKey(_type))
                .fadeIn(duration: 300.ms)
                .moveY(begin: -4, end: 0, duration: 300.ms),
          ),
        ]),
      ]);

  Widget _editor() => RallyCard(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
        child: Column(children: [
          TextField(
            controller: _text,
            maxLength: 1000,
            minLines: 4,
            maxLines: 9,
            onChanged: (_) => _onEdited(),
            style: AppText.body.copyWith(fontSize: 15, height: 1.5),
            decoration: InputDecoration(hintText: _type.placeholder, border: InputBorder.none, counterText: ''),
          ),
          Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final tag in feedHashtags) ...[
                    GestureDetector(
                      onTap: () => _addTag(tag),
                      child: RallyChip(label: tag, tone: ChipTone.court)
                          .animate(key: ValueKey('$tag-${_tagPops[tag] ?? 0}'), autoPlay: _tagPops.containsKey(tag), value: _tagPops.containsKey(tag) ? 0 : 1)
                          .scaleXY(begin: 1.2, end: 1, duration: 350.ms, curve: AppMotion.spring),
                    ),
                    const SizedBox(width: 6),
                  ],
                ]),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _text,
              builder: (_, v, _) => Text('${v.text.length}/1000', style: AppText.num(11.5, weight: FontWeight.w600, color: v.text.length > 900 ? AppColors.coral600 : AppColors.muted)),
            ),
          ]),
        ]),
      ).animate(key: ValueKey('shake$_shake'), autoPlay: _shake > 0, value: _shake > 0 ? 0 : 1).custom(
            duration: 450.ms,
            builder: (_, v, child) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 8 * (1 - v), 0), child: child),
          );

  Widget _media() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title: 'Ảnh & video', icon: Symbols.movie_rounded, trailing: Text('Video tối đa 60 giây', style: AppText.small)),
        FeedMediaZone(autoStart: _autoVideo),
        const SizedBox(height: 10),
        Row(children: [
          const RallyChip(label: 'Đo tốc độ smash · Sắp có', icon: Symbols.speed_rounded, tone: ChipTone.gold),
          const Spacer(),
          Text('Ngoài phạm vi bản đầu', style: AppText.small.copyWith(fontSize: 11)),
        ]),
      ]);

  Widget _attachments() {
    final m = _match == null ? null : feedMatchOptions[_match!];
    Widget attach({required Key key, required IconData icon, required Color bg, required Color fg, required Widget body, required VoidCallback onRemove}) => Padding(
          key: key,
          padding: const EdgeInsets.only(bottom: 8),
          child: RallyCard(
            tone: CardTone.flat,
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(children: [
              IconTile(icon: icon, bg: bg, fg: fg),
              const SizedBox(width: 10),
              Expanded(child: body),
              IconButton(tooltip: 'Gỡ', onPressed: onRemove, icon: const Icon(Symbols.close_rounded, size: 20, color: AppColors.muted)),
            ]),
          ),
        ).animate().fadeIn(duration: 250.ms).scaleXY(begin: .95, end: 1, duration: 300.ms, curve: AppMotion.easeOut);

    Widget tool(IconData icon, String label, VoidCallback onTap) => Expanded(
          child: RallyCard(
            tone: CardTone.soft,
            padding: const EdgeInsets.symmetric(vertical: 10),
            onTap: onTap,
            child: Column(children: [Icon(icon, color: AppColors.court600, size: 22), const SizedBox(height: 4), Text(label, style: AppText.label.copyWith(fontSize: 12))]),
          ),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader(title: 'Gắn kèm', icon: Symbols.attach_file_rounded),
      AnimatedSize(
        duration: AppMotion.fast,
        curve: AppMotion.easeOut,
        alignment: Alignment.topCenter,
        child: Column(children: [
          if (m != null)
            attach(
              key: ValueKey('m$_match'),
              icon: Symbols.scoreboard_rounded,
              bg: AppColors.gold100,
              fg: AppColors.goldText,
              onRemove: () => setState(() => _match = null),
              body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  RallyChip(
                    label: '${fmtSigned(m.eloDelta)} Elo',
                    icon: m.eloDelta > 0 ? Symbols.arrow_upward_rounded : Symbols.arrow_downward_rounded,
                    tone: m.eloDelta > 0 ? ChipTone.limeSoft : ChipTone.coral,
                  ),
                  const SizedBox(width: 6),
                  Flexible(child: Text(m.when, style: AppText.small.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                ]),
                const SizedBox(height: 4),
                Text(m.title, style: AppText.label),
                Text(m.sets, style: AppText.num(11.5, weight: FontWeight.w600, color: AppColors.muted)),
              ]),
            ),
          if (_venue != null)
            attach(
              key: ValueKey('v${_venue!.id}'),
              icon: Symbols.location_on_rounded,
              bg: AppColors.court100,
              fg: AppColors.court600,
              onRemove: () => setState(() => _venue = null),
              body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_venue!.name, style: AppText.label),
                Text(_venue!.address, style: AppText.small),
              ]),
            ),
        ]),
      ),
      Row(children: [
        tool(Symbols.scoreboard_rounded, 'Gắn trận', _openMatchSheet),
        const SizedBox(width: 8),
        tool(Symbols.location_on_rounded, 'Gắn sân', _openVenueSheet),
        const SizedBox(width: 8),
        tool(Symbols.person_add_rounded, 'Gắn bạn bè', _openFriendSheet),
      ]),
      if (_tagged.isNotEmpty) ...[
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final id in feedTaggableIds.where(_tagged.contains))
            Container(
              key: ValueKey('tag$id'),
              height: 32,
              padding: const EdgeInsets.only(left: 4, right: 2),
              decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(AppRadius.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 24, height: 24, child: FittedBox(child: RallyAvatar(initials: Canon.byId(id).initials, tint: Canon.byId(id).tint, size: AvatarSize.sm))),
                const SizedBox(width: 5),
                Text('@${Canon.byId(id).name}', style: AppText.smallStrong.copyWith(color: AppColors.court700)),
                GestureDetector(
                  onTap: () => setState(() => _tagged.remove(id)),
                  child: const Padding(padding: EdgeInsets.all(4), child: Icon(Symbols.close_rounded, size: 15, color: AppColors.court700)),
                ),
              ]),
            ).animate().fadeIn(duration: 200.ms).scaleXY(begin: .8, end: 1, duration: 300.ms, curve: AppMotion.spring),
        ]),
      ],
    ]);
  }

  Widget _options() => RallyCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(children: [
          _toggle(Symbols.notifications_active_rounded, 'Báo cho thành viên', 'Gửi thông báo tới ${Canon.smashers.members} thành viên', _notify, (v) => setState(() => _notify = v), divider: false),
          _toggle(Symbols.forum_rounded, 'Cho phép bình luận', 'Tắt nếu chỉ là thông báo', _allowComments, (v) => setState(() => _allowComments = v)),
        ]),
      );

  Widget _toggle(IconData icon, String title, String sub, bool value, ValueChanged<bool> onChanged, {bool divider = true}) => RallyListRow(
        divider: divider,
        leading: IconTile(icon: icon, bg: AppColors.ink100, fg: AppColors.ink700, size: 36),
        title: title,
        subtitle: sub,
        onTap: () => onChanged(!value),
        trailing: Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: AppColors.court600),
      );
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});
  final IconData icon;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? AppColors.court50 : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? AppColors.court600 : AppColors.line, width: 1.5),
          ),
          child: Row(children: [
            IconTile(icon: icon, bg: selected ? AppColors.court100 : AppColors.ink100, fg: selected ? AppColors.court600 : AppColors.ink700),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: AppText.bodyStrong), Text(subtitle, style: AppText.small)])),
            Icon(selected ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, color: selected ? AppColors.court600 : AppColors.ink300, fill: 1),
          ]),
        ),
      );
}
