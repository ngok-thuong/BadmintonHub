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
import '../../../l10n/l10n.dart';
import '../data/club_providers.dart' show clubLiveModeProvider;
import '../data/feed_mock.dart';
import 'widgets/club_async.dart';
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
      showRallyToast(context, context.l10n.postCreateEmptyToast, icon: Symbols.edit_rounded);
      return;
    }
    showRallyToast(context, context.l10n.postCreatePostedToast(Canon.smashers.name), icon: Symbols.send_rounded);
    context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed');
  }

  // ───────────── Sheets ─────────────

  void _openAudienceSheet() => showRallySheet<void>(
    context,
    title: context.l10n.postCreateAudienceTitle,
    subtitle: context.l10n.postCreateAudienceSubtitle,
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
        return Column(
          children: [
            option(false, Symbols.groups_rounded, context.l10n.postCreateAudienceMembers, context.l10n.postCreateAudienceMembersSub(Canon.smashers.members, 'Smashers Q7')),
            option(true, Symbols.public_rounded, context.l10n.postCreateAudiencePublic, context.l10n.postCreateAudiencePublicSub),
            const SizedBox(height: 6),
            RallyButton(label: context.l10n.commonDone, expand: true, variant: ButtonVariant.ink, onPressed: () => Navigator.pop(ctx)),
          ],
        );
      },
    ),
  );

  void _openMatchSheet() => showRallySheet<void>(
    context,
    title: context.l10n.postCreateMatchSheetTitle,
    subtitle: context.l10n.postCreateMatchSheetSubtitle,
    child: Builder(
      builder: (ctx) => Column(
        children: [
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
        ],
      ),
    ),
  );

  void _openVenueSheet() {
    final venues = ref.read(venuesProvider);
    showRallySheet<void>(
      context,
      title: context.l10n.postCreateTagVenue,
      subtitle: context.l10n.postCreateNearest,
      child: Builder(
        builder: (ctx) => Column(
          children: [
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
          ],
        ),
      ),
    );
  }

  void _openFriendSheet() {
    var query = '';
    showRallySheet<void>(
      context,
      title: context.l10n.postCreateTagFriends,
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          final list = feedTaggableIds.map(Canon.byId).where((p) => p.name.toLowerCase().contains(query.toLowerCase())).toList();
          return Column(
            children: [
              TextField(
                onChanged: (v) => setSheet(() => query = v),
                decoration: InputDecoration(
                  hintText: context.l10n.postCreateFriendSearchHint,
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
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(context.l10n.postCreateNoMemberFound, style: AppText.small),
                ),
              const SizedBox(height: 10),
              RallyButton(label: context.l10n.postCreateTagCount(_tagged.length), expand: true, onPressed: () => Navigator.pop(ctx)),
            ],
          );
        },
      ),
    );
  }

  // ───────────── Build ─────────────

  void _back() => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed');

  @override
  Widget build(BuildContext context) {
    // Signed in: nothing to post to until the feed API (F09) exists; the composer stays in the preview.
    if (ref.watch(clubLiveModeProvider) != false) {
      return RallyPage(
        appBar: RallyAppBar(title: context.l10n.postCreateTitle, showBack: true, onBack: _back),
        children: [
          ClubComingSoon(icon: Symbols.edit_square_rounded, title: context.l10n.feedComingSoonTitle, message: context.l10n.postComingSoonBody, actionLabel: context.l10n.commonBack, onAction: _back),
        ],
      );
    }
    final me = ref.watch(meProvider);
    final sections = <Widget>[_author(me), _typePicker(), _editor(), _media(), _attachments(), _options()];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: Canon.smashers.name,
        title: context.l10n.postCreateTitle,
        showBack: true,
        onBack: _back,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: _saving
                  ? RallyChip(key: const ValueKey('saving'), label: context.l10n.postCreateSaving, icon: Symbols.progress_activity_rounded)
                  : RallyChip(key: const ValueKey('saved'), label: context.l10n.postCreateDraftSaved, icon: Symbols.cloud_done_rounded, tone: ChipTone.limeSoft),
            ),
          ),
        ],
      ),
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(label: context.l10n.postCreatePublish, icon: Symbols.send_rounded, size: ButtonSize.lg, onPressed: _post),
          ),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _author(Player me) => Row(
    children: [
      RallyAvatar(initials: me.initials, me: true, size: AvatarSize.lg),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(me.name, style: AppText.h3),
                const SizedBox(width: 6),
                RallyChip(label: me.tier, tone: ChipTone.gold),
              ],
            ),
            const SizedBox(height: 4),
            PressScale(
              onTap: _openAudienceSheet,
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Symbols.groups_rounded, size: 16, color: AppColors.court700),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _publicAudience ? context.l10n.postCreatePublicInExplore : context.l10n.postCreateMembersOf(Canon.smashers.name),
                        overflow: TextOverflow.ellipsis,
                        style: AppText.label.copyWith(color: AppColors.court700),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Symbols.expand_more_rounded, size: 16, color: AppColors.court700),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _typePicker() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.l10n.postCreateTypeLabel, style: AppText.micro),
      const SizedBox(height: 8),
      FeedBleedRow(
        height: 32,
        children: [for (final t in FeedPostType.values) FeedSelectChip(label: t.label, icon: _typeIcons[t], selected: _type == t, onTap: () => setState(() => _type = t))],
      ),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 0),
            child: Icon(Symbols.lightbulb_rounded, size: 16, color: AppColors.muted),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(_type.hint, key: ValueKey(_type), style: AppText.small).animate(key: ValueKey(_type)).fadeIn(duration: 300.ms).moveY(begin: -4, end: 0, duration: 300.ms),
          ),
        ],
      ),
    ],
  );

  Widget _editor() =>
      RallyCard(
            child: Column(
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 120),
                  child: TextField(
                    controller: _text,
                    maxLength: 1000,
                    minLines: 1,
                    maxLines: 9,
                    onChanged: (_) => _onEdited(),
                    style: AppText.body.copyWith(fontSize: 16, height: 24 / 16),
                    decoration: InputDecoration(
                      hintText: _type.placeholder,
                      hintStyle: AppText.body.copyWith(fontSize: 16, height: 24 / 16, color: AppColors.ink400),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                      counterText: '',
                    ),
                  ),
                ),
                const Divider(height: 1, thickness: 1, color: AppColors.ink100),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final tag in feedHashtags) ...[
                              GestureDetector(
                                onTap: () => _addTag(tag),
                                child: RallyChip(label: tag, tone: ChipTone.court)
                                    .animate(key: ValueKey('$tag-${_tagPops[tag] ?? 0}'), autoPlay: _tagPops.containsKey(tag), value: _tagPops.containsKey(tag) ? 0 : 1)
                                    .scaleXY(begin: 1.2, end: 1, duration: 350.ms, curve: AppMotion.spring),
                              ),
                              const SizedBox(width: 6),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _text,
                      builder: (_, v, _) => Text(
                        '${v.text.length}/1000',
                        style: AppText.num(11.5, weight: FontWeight.w600, color: v.text.length > 900 ? AppColors.coral600 : AppColors.muted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          )
          .animate(key: ValueKey('shake$_shake'), autoPlay: _shake > 0, value: _shake > 0 ? 0 : 1)
          .custom(
            duration: 450.ms,
            builder: (_, v, child) => Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 8 * (1 - v), 0), child: child),
          );

  Widget _media() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: context.l10n.postCreateMedia,
        icon: Symbols.movie_rounded,
        trailing: Text(context.l10n.postCreateVideoLimit(60), style: AppText.small),
      ),
      FeedMediaZone(autoStart: _autoVideo),
      const SizedBox(height: 8),
      Row(
        children: [
          RallyChip(label: context.l10n.postCreateSmashSpeedSoon, icon: Symbols.speed_rounded, tone: ChipTone.gold),
          const SizedBox(width: 8),
          Flexible(
            child: Text(context.l10n.postCreateOutOfScope, style: AppText.small.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis),
          ),
        ],
      ),
    ],
  );

  Widget _attachments() {
    final m = _match == null ? null : feedMatchOptions[_match!];
    Widget attach({required Key key, required IconData icon, required Color bg, required Color fg, required Widget body, required VoidCallback onRemove}) => Padding(
      key: key,
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.line, width: 1.5),
        ),
        child: Row(
          children: [
            IconTile(icon: icon, bg: bg, fg: fg, filled: true),
            const SizedBox(width: 12),
            Expanded(child: body),
            FeedIconBtn(icon: Symbols.close_rounded, size: 36, iconSize: 20, tooltip: context.l10n.postCreateUntag, onTap: onRemove),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .92, end: 1, duration: 500.ms, curve: AppMotion.spring);

    Widget tool(IconData icon, Color color, String label, VoidCallback onTap) => Expanded(
      child: PressScale(
        onTap: onTap,
        scale: .965,
        child: RallyCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(label, style: AppText.smallStrong),
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: context.l10n.postCreateAttachments, icon: Symbols.attach_file_rounded),
        AnimatedSize(
          duration: AppMotion.fast,
          curve: AppMotion.easeOut,
          alignment: Alignment.topCenter,
          child: Column(
            children: [
              if (m != null)
                attach(
                  key: ValueKey('m$_match'),
                  icon: Symbols.scoreboard_rounded,
                  bg: AppColors.gold100,
                  fg: AppColors.goldText,
                  onRemove: () => setState(() => _match = null),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          FeedRoleChip(
                            '${fmtSigned(m.eloDelta)} Elo',
                            icon: m.eloDelta > 0 ? Symbols.arrow_upward_rounded : null,
                            tone: m.eloDelta > 0 ? ChipTone.limeSoft : ChipTone.coral,
                            fontSize: 11.5,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(m.when, style: AppText.small.copyWith(fontSize: 11.5), overflow: TextOverflow.ellipsis),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(m.title, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        m.sets,
                        style: AppText.num(11, weight: FontWeight.w500, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
              if (_venue != null)
                attach(
                  key: ValueKey('v${_venue!.id}'),
                  icon: Symbols.location_on_rounded,
                  bg: AppColors.court100,
                  fg: AppColors.court600,
                  onRemove: () => setState(() => _venue = null),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_venue!.name, style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(_venue!.address, style: AppText.small.copyWith(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
            ],
          ),
        ),
        Row(
          children: [
            tool(Symbols.scoreboard_rounded, AppColors.gold600, context.l10n.feedAttachMatch, _openMatchSheet),
            const SizedBox(width: 8),
            tool(Symbols.location_on_rounded, AppColors.court600, context.l10n.postCreateTagVenue, _openVenueSheet),
            const SizedBox(width: 8),
            tool(Symbols.person_add_rounded, AppColors.lime600, context.l10n.postCreateTagFriends, _openFriendSheet),
          ],
        ),
        if (_tagged.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in feedTaggableIds.where(_tagged.contains))
                Container(
                  key: ValueKey('tag$id'),
                  height: 32,
                  padding: const EdgeInsets.only(left: 4, right: 6),
                  decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: FittedBox(
                          child: RallyAvatar(initials: Canon.byId(id).initials, tint: Canon.byId(id).tint, size: AvatarSize.sm),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text('@${Canon.byId(id).name}', style: AppText.smallStrong.copyWith(fontSize: 12.5)),
                      const SizedBox(width: 6),
                      FeedIconBtn(icon: Symbols.close_rounded, size: 24, iconSize: 16, tooltip: context.l10n.postCreateUntag, onTap: () => setState(() => _tagged.remove(id))),
                    ],
                  ),
                ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .92, end: 1, duration: 400.ms, curve: AppMotion.spring),
            ],
          ),
        ],
      ],
    );
  }

  Widget _options() => RallyCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      children: [
        _toggle(Symbols.notifications_active_rounded, context.l10n.postCreateNotifyMembers, context.l10n.postCreateNotifyMembersSub(Canon.smashers.members), _notify, (v) => setState(() => _notify = v), divider: false),
        _toggle(Symbols.forum_rounded, context.l10n.postCreateAllowComments, context.l10n.postCreateAllowCommentsSub, _allowComments, (v) => setState(() => _allowComments = v)),
      ],
    ),
  );

  Widget _toggle(IconData icon, String title, String sub, bool value, ValueChanged<bool> onChanged, {bool divider = true}) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => onChanged(!value),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: divider ? const Border(top: BorderSide(color: AppColors.ink100)) : null,
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.muted, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
                Text(sub, style: AppText.small.copyWith(height: 20 / 12)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          RallyToggle(value: value, onChanged: onChanged),
        ],
      ),
    ),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(color: selected ? AppColors.ink900 : AppColors.ink100, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, color: selected ? Colors.white : AppColors.ink700, size: 24),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.bodyStrong.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700, color: selected ? Colors.white : AppColors.ink700),
                ),
                Text(subtitle, style: AppText.small.copyWith(color: (selected ? Colors.white : AppColors.ink700).withValues(alpha: .7))),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
