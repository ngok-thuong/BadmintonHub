// Tạo bài viết — mirrors prototype/pages/club/post-create.html, on F09.
// Loại bài (gợi ý + placeholder đổi theo loại; Thông báo chỉ khi có feed.announce) · nội dung (≤ 1.000, nháp lưu trên
// máy) · ảnh (≤ 10, ≤ 10 MB, kiểm tra trên máy; mỗi ảnh POST /media/uploads → PUT → complete, có tiến độ) · gắn trận / sân
// / bạn (sheet) · phạm vi · báo cho thành viên (Thông báo) · bình luận · Đăng = POST /clubs/{id}/posts + Idempotency-Key.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/mock/canon.dart' show VenueSummary;
import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_models.dart' show ApiException;
import '../../profile/data/player_models.dart' show MatchHistory;
import '../../profile/data/profile_providers.dart' show myProfileProvider;
import '../data/club_providers.dart' show clubCanProvider, clubDetailProvider, clubLiveModeProvider, clubMembersProvider;
import '../data/feed_api.dart' show PostCreateInput;
import '../data/feed_draft.dart';
import '../data/feed_models.dart';
import '../data/feed_picker.dart';
import '../data/feed_providers.dart';
import '../domain/feed_media_rules.dart';
import 'widgets/club_async.dart';
import 'widgets/feed_media_zone.dart';
import 'widgets/feed_parts.dart';

const _maxTags = 10;

class PostCreateScreen extends ConsumerStatefulWidget {
  const PostCreateScreen({super.key, required this.id});
  final String id;

  @override
  ConsumerState<PostCreateScreen> createState() => _PostCreateScreenState();
}

class _PostCreateScreenState extends ConsumerState<PostCreateScreen> {
  final _text = TextEditingController();
  final _idem = const Uuid().v4();
  FeedType _type = FeedType.moment;
  bool _publicAudience = false;
  bool _saving = false;
  bool _draftLoaded = false;
  Timer? _saveT;
  MatchHistory? _match;
  VenueSummary? _venue;
  final _tagged = <String, String>{}; // user id → name
  bool _notify = false;
  bool _allowComments = true;
  int _shake = 0;
  final _tagPops = <String, int>{};
  final _photos = <ComposerPhoto>[];
  bool _posting = false;
  bool _init = false;

  static const _typeIcons = {
    FeedType.moment: Symbols.photo_camera_rounded,
    FeedType.announcement: Symbols.campaign_rounded,
    FeedType.findPartner: Symbols.person_search_rounded,
    FeedType.qa: Symbols.help_rounded,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final q = GoRouterState.of(context).uri.queryParameters;
    _type = FeedType.parse(q['type']) ?? FeedType.moment;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ref.read(clubLiveModeProvider) != true) return;
      if (q['sheet'] == 'match') _openMatchSheet();
      if (q['photos'] == '1') _pickPhotos();
    });
    _restoreDraft();
  }

  Future<void> _restoreDraft() async {
    final d = await ref.read(feedDraftStoreProvider).read(widget.id);
    if (!mounted) return;
    setState(() => _draftLoaded = true);
    if (d != null && d.isNotEmpty && _text.text.isEmpty) {
      _text.text = d;
      showRallyToast(context, context.l10n.feedDraftRestored, icon: Symbols.cloud_done_rounded);
    }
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
    _saveT = Timer(700.ms, () async {
      await ref.read(feedDraftStoreProvider).write(widget.id, _text.text);
      if (mounted) setState(() => _saving = false);
    });
  }

  void _addTag(String tag) {
    if (!_text.text.contains(tag)) {
      _text.text = '${_text.text.trimRight()} $tag'.trimLeft();
      _text.selection = TextSelection.collapsed(offset: _text.text.length);
      _onEdited();
    }
    setState(() => _tagPops[tag] = (_tagPops[tag] ?? 0) + 1);
  }

  // ───────────── Photos ─────────────

  Future<void> _pickPhotos() async {
    final l = context.l10n;
    final left = feedMaxImages - _photos.length;
    if (left <= 0) {
      showRallyToast(context, l.feedPhotoMaxReached, icon: Symbols.photo_library_rounded);
      return;
    }
    final List<RawPick> raw;
    try {
      raw = await ref.read(feedImagePickerProvider)(limit: left);
    } catch (_) {
      return;
    }
    if (!mounted || raw.isEmpty) return;
    final r = checkPicks(raw, alreadyPicked: _photos.length);
    if (r.rejected.isNotEmpty) {
      final (name, why) = r.rejected.first;
      showRallyToast(context, switch (why) {
        PickRejection.tooBig => l.feedPhotoTooBig(name),
        PickRejection.badType => l.feedPhotoBadType(name),
        PickRejection.tooMany => l.feedPhotoMaxReached,
      }, icon: Symbols.error_rounded);
    }
    final added = [for (final img in r.ok) ComposerPhoto(img)];
    setState(() => _photos.addAll(added));
    for (final p in added) {
      unawaited(_upload(p));
    }
  }

  Future<void> _upload(ComposerPhoto p) async {
    setState(() {
      p.error = null;
      p.progress = 0;
    });
    try {
      final m = await ref
          .read(feedActionsProvider)
          .uploadImage(
            p.image,
            clubId: widget.id,
            onProgress: (v) {
              if (mounted && _photos.contains(p)) setState(() => p.progress = v);
            },
          );
      if (!mounted || !_photos.contains(p)) return;
      setState(() => p.media = m);
      if (m.status == MediaStatus.failed) setState(() => p.error = const ApiException('MEDIA_FAILED', ''));
    } catch (e) {
      if (!mounted || !_photos.contains(p)) return;
      setState(() => p.error = e);
      showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
    }
  }

  bool get _uploading => _photos.any((p) => p.uploading);

  // ───────────── Publish ─────────────

  Future<void> _post() async {
    final l = context.l10n;
    final body = _text.text.trim();
    if (body.isEmpty && _photos.isEmpty) {
      setState(() => _shake++);
      showRallyToast(context, l.feedErrPostEmpty, icon: Symbols.edit_rounded);
      return;
    }
    if (_uploading) return;
    if (_photos.any((p) => p.failed)) {
      showRallyToast(context, l.feedErrMediaFailed, icon: Symbols.error_rounded);
      return;
    }
    setState(() => _posting = true);
    try {
      final post = await ref
          .read(feedActionsProvider)
          .createPost(
            widget.id,
            PostCreateInput(
              type: _type,
              body: body.isEmpty ? null : body,
              mediaIds: [for (final p in _photos) p.media!.id],
              matchId: _match?.id,
              venueId: _venue?.id,
              taggedUserIds: _tagged.keys.toList(),
              isPublic: _publicAudience,
              allowComments: _allowComments,
              notifyMembers: _type == FeedType.announcement && _notify,
            ),
            idempotencyKey: _idem,
          );
      await ref.read(feedDraftStoreProvider).clear(widget.id);
      if (!mounted) return;
      showRallyToast(context, post.processing ? l.feedPostedProcessingToast : l.feedPostedToast(post.clubName), icon: Symbols.send_rounded);
      _back();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _posting = false;
        if (e is ApiException && (e.code == 'POST_EMPTY' || e.code == 'POST_BODY_TOO_LONG' || e.code == 'CONTENT_BLOCKED')) _shake++;
      });
      showRallyToast(context, feedErrorText(context, e), icon: Symbols.error_rounded);
    }
  }

  // ───────────── Sheets ─────────────

  void _openAudienceSheet() {
    final club = ref.read(clubDetailProvider(widget.id)).value;
    showRallySheet<void>(
      context,
      title: context.l10n.postCreateAudienceTitle,
      subtitle: context.l10n.postCreateAudienceSubtitle,
      child: StatefulBuilder(
        builder: (ctx, setSheet) {
          Widget option(bool public, IconData icon, String title, String sub) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _SheetOption(
              key: Key('audience_${public ? 'public' : 'club'}'),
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
              option(
                false,
                Symbols.groups_rounded,
                context.l10n.postCreateAudienceMembers,
                context.l10n.postCreateAudienceMembersSub(club?.memberCount ?? 0, club?.name ?? ''),
              ),
              option(true, Symbols.public_rounded, context.l10n.postCreateAudiencePublic, context.l10n.postCreateAudiencePublicSub),
              const SizedBox(height: 6),
              RallyButton(label: context.l10n.commonDone, expand: true, variant: ButtonVariant.ink, onPressed: () => Navigator.pop(ctx)),
            ],
          );
        },
      ),
    );
  }

  String _matchTitle(MatchHistory m) => '${m.teamA.map((p) => p.name).join(' & ')} ${m.gamesWon}–${m.gamesLost} ${m.teamB.map((p) => p.name).join(' & ')}';

  void _openMatchSheet() => showRallySheet<void>(
    context,
    title: context.l10n.postCreateMatchSheetTitle,
    subtitle: context.l10n.postCreateMatchSheetSubtitle,
    child: Consumer(
      builder: (ctx, ref, _) {
        final async = ref.watch(feedMyMatchesProvider);
        final list = async.value;
        if (list == null) {
          return async.hasError
              ? ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(feedMyMatchesProvider))
              : const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator.adaptive());
        }
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(ctx.l10n.feedNoMatches, key: const Key('composer_no_matches'), style: AppText.small, textAlign: TextAlign.center),
          );
        }
        return Column(
          children: [
            for (final (i, m) in list.indexed)
              RallyListRow(
                key: Key('composer_match_${m.id}'),
                divider: i > 0,
                leading: IconTile(
                  icon: m.won ? Symbols.emoji_events_rounded : Symbols.sports_tennis_rounded,
                  bg: m.won ? AppColors.lime100 : AppColors.coral100,
                  fg: m.won ? AppColors.limeText : AppColors.coral600,
                ),
                title: _matchTitle(m),
                subtitle: [fmtDate(m.playedAt), ?m.venueName, if (m.delta != null) '${fmtSigned(m.delta!)} Elo'].join(' · '),
                trailing: Icon(
                  _match?.id == m.id ? Symbols.check_circle_rounded : Symbols.add_circle_rounded,
                  fill: _match?.id == m.id ? 1 : 0,
                  color: AppColors.court600,
                ),
                onTap: () {
                  setState(() => _match = m);
                  Navigator.pop(ctx);
                },
              ),
          ],
        );
      },
    ),
  );

  void _openVenueSheet() => showRallySheet<void>(
    context,
    title: context.l10n.postCreateTagVenue,
    subtitle: context.l10n.postCreateNearest,
    child: Consumer(
      builder: (ctx, ref, _) {
        final async = ref.watch(feedNearVenuesProvider);
        final venues = async.value;
        if (venues == null) {
          return async.hasError
              ? ClubErrorView(error: async.error!, onRetry: () => ref.invalidate(feedNearVenuesProvider))
              : const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator.adaptive());
        }
        if (venues.isEmpty) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Text(ctx.l10n.feedNoVenues, style: AppText.small),
          );
        }
        return Column(
          children: [
            for (final (i, v) in venues.indexed)
              RallyListRow(
                key: Key('composer_venue_${v.id}'),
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
        );
      },
    ),
  );

  void _openFriendSheet() {
    var query = '';
    final meId = ref.read(feedMeIdProvider);
    showRallySheet<void>(
      context,
      title: context.l10n.postCreateTagFriends,
      subtitle: context.l10n.feedTagMax,
      child: Consumer(
        builder: (ctx, ref, _) => StatefulBuilder(
          builder: (ctx, setSheet) {
            final members = ref.watch(clubMembersProvider(widget.id)).value?.items ?? const [];
            final list = [
              for (final m in members)
                if (m.userId != meId && m.player.name.toLowerCase().contains(query.toLowerCase())) m,
            ];
            void toggle(String id, String name) {
              setState(() {
                if (_tagged.containsKey(id)) {
                  _tagged.remove(id);
                } else if (_tagged.length < _maxTags) {
                  _tagged[id] = name;
                } else {
                  showRallyToast(context, context.l10n.feedTagMax, icon: Symbols.person_add_rounded);
                }
              });
              setSheet(() {});
            }

            return Column(
              children: [
                TextField(
                  onChanged: (v) => setSheet(() => query = v),
                  decoration: InputDecoration(
                    hintText: ctx.l10n.postCreateFriendSearchHint,
                    prefixIcon: const Icon(Symbols.search_rounded, color: AppColors.muted),
                    filled: true,
                    fillColor: AppColors.ink100,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 6),
                for (final (i, m) in list.indexed)
                  RallyListRow(
                    key: Key('composer_tag_${m.userId}'),
                    divider: i > 0,
                    leading: RallyAvatar(initials: m.player.initials, tint: m.player.tint),
                    title: m.player.name,
                    subtitle: m.player.elo == null ? null : '${m.player.tier} · ${fmtElo(m.player.elo!)}',
                    trailing: Checkbox.adaptive(
                      value: _tagged.containsKey(m.userId),
                      activeColor: AppColors.court600,
                      onChanged: (_) => toggle(m.userId, m.player.name),
                    ),
                    onTap: () => toggle(m.userId, m.player.name),
                  ),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(ctx.l10n.postCreateNoMemberFound, style: AppText.small),
                  ),
                const SizedBox(height: 10),
                RallyButton(label: ctx.l10n.postCreateTagCount(_tagged.length), expand: true, onPressed: () => Navigator.pop(ctx)),
              ],
            );
          },
        ),
      ),
    );
  }

  // ───────────── Build ─────────────

  void _back() => context.canPop() ? context.pop() : context.go('/clubs/${widget.id}/feed');

  String _hint(FeedType t) => switch (t) {
    FeedType.moment => context.l10n.feedHintMoment,
    FeedType.announcement => context.l10n.feedHintAnnouncement,
    FeedType.findPartner => context.l10n.feedHintFindPartner,
    FeedType.qa => context.l10n.feedHintQa,
  };

  String _placeholder(FeedType t) => switch (t) {
    FeedType.moment => context.l10n.feedPlaceholderMoment,
    FeedType.announcement => context.l10n.feedPlaceholderAnnouncement,
    FeedType.findPartner => context.l10n.feedPlaceholderFindPartner,
    FeedType.qa => context.l10n.feedPlaceholderQa,
  };

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final live = ref.watch(clubLiveModeProvider);
    if (live != true) {
      return RallyPage(
        appBar: RallyAppBar(title: l.postCreateTitle, showBack: true, onBack: _back),
        children: [
          if (live == false)
            RallyStateView(
              icon: Symbols.edit_square_rounded,
              title: l.feedSignInTitle,
              message: l.feedSignInBody,
              primaryLabel: l.feedSignInCta,
              onPrimary: () => context.go('/login'),
            )
          else
            const ClubSkeleton(hero: false, cards: 2),
        ],
      );
    }
    final canAnnounce = ref.watch(clubCanProvider((widget.id, 'feed.announce')));
    if (_type == FeedType.announcement && !canAnnounce && ref.watch(clubDetailProvider(widget.id)).hasValue) _type = FeedType.moment;
    final clubName = ref.watch(clubDetailProvider(widget.id)).value?.name ?? '';
    final sections = <Widget>[_author(clubName), _typePicker(canAnnounce), _editor(), _media(), _attachments(), _options()];
    final waiting = _uploading;
    return RallyPage(
      appBar: RallyAppBar(
        kicker: clubName,
        title: l.postCreateTitle,
        showBack: true,
        onBack: _back,
        actions: [
          if (_draftLoaded)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: AnimatedSwitcher(
                duration: AppMotion.fast,
                child: _saving
                    ? RallyChip(key: const ValueKey('saving'), label: l.postCreateSaving, icon: Symbols.progress_activity_rounded)
                    : RallyChip(key: const ValueKey('saved'), label: l.postCreateDraftSaved, icon: Symbols.cloud_done_rounded, tone: ChipTone.limeSoft),
              ),
            ),
        ],
      ),
      bottomBar: ActionBar(
        children: [
          Expanded(
            child: RallyButton(
              key: const Key('composer_publish'),
              label: waiting ? l.feedPhotoUploading(_photos.where((p) => p.done).length, _photos.length) : (_posting ? l.feedPosting : l.postCreatePublish),
              icon: waiting ? Symbols.cloud_upload_rounded : Symbols.send_rounded,
              size: ButtonSize.lg,
              loading: _posting,
              onPressed: waiting || _posting ? null : _post,
            ),
          ),
        ],
      ),
      children: [for (var i = 0; i < sections.length; i++) Reveal(index: i, child: sections[i])],
    );
  }

  Widget _author(String clubName) {
    final me = ref.watch(myProfileProvider).value;
    return Row(
      children: [
        RallyAvatar(initials: me?.initials ?? '', me: true, size: AvatarSize.lg),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(me?.name ?? '', style: AppText.h3, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (me?.rating?.tierName.isNotEmpty ?? false) ...[const SizedBox(width: 6), RallyChip(label: me!.rating!.tierName, tone: ChipTone.gold)],
                ],
              ),
              const SizedBox(height: 4),
              PressScale(
                onTap: _openAudienceSheet,
                child: Container(
                  key: const Key('composer_audience'),
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: AppColors.court100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_publicAudience ? Symbols.public_rounded : Symbols.groups_rounded, size: 16, color: AppColors.court700),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _publicAudience ? context.l10n.postCreatePublicInExplore : context.l10n.postCreateMembersOf(clubName),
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
  }

  Widget _typePicker(bool canAnnounce) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(context.l10n.postCreateTypeLabel, style: AppText.micro),
      const SizedBox(height: 8),
      FeedBleedRow(
        height: 32,
        children: [
          for (final t in FeedType.values)
            if (t != FeedType.announcement || canAnnounce)
              FeedSelectChip(
                key: Key('composer_type_${t.api}'),
                label: feedTypeLabel(context, t),
                icon: _typeIcons[t],
                selected: _type == t,
                onTap: () => setState(() => _type = t),
              ),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Symbols.lightbulb_rounded, size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _hint(_type),
              key: ValueKey(_type),
              style: AppText.small,
            ).animate(key: ValueKey(_type)).fadeIn(duration: 300.ms).moveY(begin: -4, end: 0, duration: 300.ms),
          ),
        ],
      ),
    ],
  );

  Widget _editor() {
    final tags = context.l10n.feedHashtagSuggestions.split(',');
    return RallyCard(
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 120),
                child: TextField(
                  key: const Key('composer_body'),
                  controller: _text,
                  maxLength: feedBodyMax,
                  minLines: 1,
                  maxLines: 9,
                  onChanged: (_) => _onEdited(),
                  style: AppText.body.copyWith(fontSize: 16, height: 24 / 16),
                  decoration: InputDecoration(
                    hintText: _placeholder(_type),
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
                          for (final tag in tags) ...[
                            GestureDetector(
                              onTap: () => _addTag(tag),
                              child: RallyChip(label: tag, tone: ChipTone.court)
                                  .animate(
                                    key: ValueKey('$tag-${_tagPops[tag] ?? 0}'),
                                    autoPlay: _tagPops.containsKey(tag),
                                    value: _tagPops.containsKey(tag) ? 0 : 1,
                                  )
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
                      '${v.text.length}/$feedBodyMax',
                      style: AppText.num(11.5, weight: FontWeight.w600, color: v.text.length > feedBodyMax - 100 ? AppColors.coral600 : AppColors.muted),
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
  }

  Widget _media() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeader(
        title: context.l10n.postCreateMedia,
        icon: Symbols.photo_library_rounded,
        trailing: Text(
          context.l10n.feedPhotoCount(_photos.length, feedMaxImages),
          style: AppText.num(12, weight: FontWeight.w600, color: AppColors.muted),
        ),
      ),
      FeedPhotoZone(
        photos: _photos,
        onPick: _pickPhotos,
        onRemove: (p) => setState(() => _photos.remove(p)),
        onRetry: _upload,
        onVideo: () => showRallyToast(context, context.l10n.feedVideoComingSoonToast, icon: Symbols.videocam_rounded),
      ),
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
    final m = _match;
    Widget attach({required Key key, required IconData icon, required Color bg, required Color fg, required Widget body, required VoidCallback onRemove}) =>
        Padding(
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
                FeedIconBtn(icon: Symbols.close_rounded, size: 44, iconSize: 20, tooltip: context.l10n.postCreateUntag, onTap: onRemove),
              ],
            ),
          ),
        ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .92, end: 1, duration: 500.ms, curve: AppMotion.spring);

    Widget tool(Key key, IconData icon, Color color, String label, VoidCallback onTap) => Expanded(
      child: PressScale(
        onTap: onTap,
        scale: .965,
        child: RallyCard(
          key: key,
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 6),
              Text(label, style: AppText.smallStrong, textAlign: TextAlign.center, maxLines: 2),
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
                  key: ValueKey('m${m.id}'),
                  icon: Symbols.scoreboard_rounded,
                  bg: AppColors.gold100,
                  fg: AppColors.goldText,
                  onRemove: () => setState(() => _match = null),
                  body: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (m.delta != null) ...[
                            FeedRoleChip(
                              '${fmtSigned(m.delta!)} Elo',
                              icon: m.delta! > 0 ? Symbols.arrow_upward_rounded : null,
                              tone: m.delta! > 0 ? ChipTone.limeSoft : ChipTone.coral,
                              fontSize: 11.5,
                            ),
                            const SizedBox(width: 6),
                          ],
                          Flexible(
                            child: Text(
                              [fmtDate(m.playedAt), ?m.venueName].join(' · '),
                              style: AppText.small.copyWith(fontSize: 11.5),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(_matchTitle(m), style: AppText.label, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        [for (final g in m.games) '${g.a}–${g.b}'].join(' · '),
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
            tool(const Key('composer_attach_match'), Symbols.scoreboard_rounded, AppColors.gold600, context.l10n.feedAttachMatch, _openMatchSheet),
            const SizedBox(width: 8),
            tool(const Key('composer_attach_venue'), Symbols.location_on_rounded, AppColors.court600, context.l10n.postCreateTagVenue, _openVenueSheet),
            const SizedBox(width: 8),
            tool(const Key('composer_attach_friends'), Symbols.person_add_rounded, AppColors.lime600, context.l10n.postCreateTagFriends, _openFriendSheet),
          ],
        ),
        if (_tagged.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final MapEntry(key: id, value: name) in _tagged.entries)
                Container(
                  key: ValueKey('tag$id'),
                  height: 32,
                  padding: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(color: AppColors.ink100, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: FittedBox(
                          child: FeedAvatar(name: name, userId: id, size: AvatarSize.sm),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 220),
                        child: Text('@$name', style: AppText.smallStrong.copyWith(fontSize: 12.5), maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      FeedIconBtn(
                        icon: Symbols.close_rounded,
                        size: 32,
                        iconSize: 16,
                        tooltip: context.l10n.postCreateUntag,
                        onTap: () => setState(() => _tagged.remove(id)),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 300.ms).scaleXY(begin: .92, end: 1, duration: 400.ms, curve: AppMotion.spring),
            ],
          ),
        ],
      ],
    );
  }

  Widget _options() {
    final members = ref.watch(clubDetailProvider(widget.id)).value?.memberCount ?? 0;
    return RallyCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        children: [
          if (_type == FeedType.announcement)
            _toggle(
              Symbols.notifications_active_rounded,
              context.l10n.postCreateNotifyMembers,
              context.l10n.postCreateNotifyMembersSub(members),
              _notify,
              (v) => setState(() => _notify = v),
              divider: false,
            ),
          _toggle(
            Symbols.forum_rounded,
            context.l10n.postCreateAllowComments,
            context.l10n.postCreateAllowCommentsSub,
            _allowComments,
            (v) => setState(() => _allowComments = v),
            divider: _type == FeedType.announcement,
          ),
        ],
      ),
    );
  }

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
  const _SheetOption({super.key, required this.icon, required this.title, required this.subtitle, required this.selected, required this.onTap});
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
