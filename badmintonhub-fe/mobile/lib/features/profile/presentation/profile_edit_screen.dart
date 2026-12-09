// Sửa hồ sơ — mirrors prototype/pages/profile/profile-edit.html (route /me/edit). F02 UC-02-02.
// Data: GET /me (myProfileProvider) → PATCH /me/profile with only the changed fields (the server takes no If-Match
// yet); "Hiện SĐT cho thành viên CLB" is a setting (PATCH /me/settings, optimistic). Signed out → the CANON preview.
// Avatar (live): pick 1 photo → POST /me/avatar:upload-url → PUT bytes → complete → PUT /me/avatar, then GET /me again.
// Signed-out CANON preview: the camera button still says "Sắp có" (never a fake success).
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/ui/ui.dart';
import '../../../l10n/l10n.dart';
import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_models.dart' show ApiException;
import '../../club/data/club_providers.dart' show clubLiveModeProvider;
import '../../club/data/feed_api.dart' show feedRepositoryProvider;
import '../../club/data/feed_providers.dart' show feedAvatarUrlProvider;
import '../../club/data/feed_picker.dart' show feedImagePickerProvider;
import '../../club/domain/feed_media_rules.dart' show PickRejection, checkPicks;
import '../../club/presentation/widgets/club_async.dart';
import '../../onboarding/data/onboarding_mock.dart' show OnboardingMock;
import '../data/player_models.dart';
import '../data/profile_providers.dart';
import '../data/settings_providers.dart';
import 'widgets/rich_segmented.dart';

class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _name = TextEditingController();
  final _nick = TextEditingController();
  final _bio = TextEditingController();
  final _dob = TextEditingController();
  final _racket = TextEditingController();
  String? _gender;
  String? _hand;
  int? _selfRating;
  final _events = <String>{};
  final _areas = <String>{};

  /// GET /me the form was filled from (the baseline for "only the changed fields").
  ProfileDetails? _base;
  bool _saving = false;
  bool _avatarBusy = false;

  /// API field → message (VALIDATION_ERROR / DISPLAY_NAME_NOT_ALLOWED / SELF_RATING_LOCKED).
  final _errors = <String, String>{};

  static final _eventLabels = {for (final e in OnboardingMock.formats.entries) e.value: e.key};
  static final _areaLabels = {for (final e in OnboardingMock.areas.entries) e.value: e.key};

  @override
  void dispose() {
    for (final c in [_name, _nick, _bio, _dob, _racket]) {
      c.dispose();
    }
    super.dispose();
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  void _fill(ProfileDetails d) {
    _base = d;
    _name.text = d.fullName ?? '';
    _nick.text = d.displayName ?? '';
    _bio.text = d.bio ?? '';
    final b = d.birthDate;
    _dob.text = b == null ? '' : '${_two(b.day)}/${_two(b.month)}/${b.year}';
    _racket.text = d.racket ?? '';
    _gender = d.gender;
    _hand = d.handedness;
    _selfRating = d.selfAssessedRating;
    _events
      ..clear()
      ..addAll(d.events);
    _areas
      ..clear()
      ..addAll(d.areas);
  }

  /// "12/04/1996" → 1996-04-12; null for an empty field; throws [FormatException] otherwise.
  static DateTime? _parseDob(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(t);
    if (m == null) throw const FormatException();
    final d = int.parse(m[1]!), mo = int.parse(m[2]!), y = int.parse(m[3]!);
    final date = DateTime(y, mo, d);
    if (date.year != y || date.month != mo || date.day != d) throw const FormatException();
    return date;
  }

  static String? _blankToNull(String s) => s.trim().isEmpty ? null : s.trim();
  static bool _sameSet(Iterable<String> a, Iterable<String> b) => a.toSet().length == b.toSet().length && a.toSet().containsAll(b);

  /// Only what differs from [_base] (UC-02-02 step 6). Fills [_errors] for what the client can check itself.
  Map<String, dynamic> _changes() {
    final b = _base!;
    final l = context.l10n;
    final out = <String, dynamic>{};
    final name = _name.text.trim();
    if (name.length < 2) _errors['full_name'] = l.profileEditNameTooShort;
    if (name != (b.fullName ?? '')) out['full_name'] = name;
    final nick = _nick.text.trim();
    // An empty display name is ignored by the server: it keeps the current one.
    if (nick.isNotEmpty && nick != (b.displayName ?? '')) out['display_name'] = nick;
    if (_blankToNull(_bio.text) != _blankToNull(b.bio ?? '')) out['bio'] = _blankToNull(_bio.text);
    if (_blankToNull(_racket.text) != _blankToNull(b.racket ?? '')) out['racket'] = _blankToNull(_racket.text);
    try {
      final dob = _parseDob(_dob.text);
      final old = b.birthDate;
      final same = dob == null ? old == null : (old != null && old.year == dob.year && old.month == dob.month && old.day == dob.day);
      if (!same) out['birth_date'] = dob == null ? null : '${dob.year}-${_two(dob.month)}-${_two(dob.day)}';
    } on FormatException {
      _errors['birth_date'] = l.profileEditBirthdayInvalid;
    }
    if (_gender != b.gender) out['gender'] = _gender;
    if (_hand != b.handedness) out['handedness'] = _hand;
    if (!_sameSet(_events, b.events)) out['events'] = _events.toList()..sort();
    if (!_sameSet(_areas, b.areas)) out['areas'] = _areas.toList();
    if (_selfRating != null && _selfRating != b.selfAssessedRating) out['self_assessed_rating'] = _selfRating;
    return out;
  }

  /// Puts the server's per-field errors under their fields; false when the error is not about one field.
  bool _fieldErrors(ApiException e) {
    final l = context.l10n;
    final d = e.details;
    switch (e.code) {
      case 'SELF_RATING_LOCKED':
        _errors['self_assessed_rating'] = e.message;
        return true;
      case 'DISPLAY_NAME_NOT_ALLOWED':
        _errors[d['field'] as String? ?? 'display_name'] = e.message;
        return true;
      case 'VALIDATION_ERROR':
        // Messages written by the service (details.field set) are Vietnamese; raw schema errors are not.
        final ours = d['field'] is String;
        for (final f in d['fields'] as List? ?? const []) {
          if (f is Map && f['field'] is String) _errors[f['field'] as String] = ours ? '${f['msg']}' : l.profileEditFieldInvalid;
        }
        if (_errors.isEmpty && ours) _errors[d['field'] as String] = e.message;
        return _errors.isNotEmpty;
    }
    return false;
  }

  Future<void> _save() async {
    if (_saving || _base == null) return;
    final l = context.l10n;
    setState(_errors.clear);
    final changes = _changes();
    if (_errors.isNotEmpty) {
      setState(() {});
      showRallyToast(context, _errors['full_name'] ?? l.profileEditFixErrors, icon: Symbols.error_rounded);
      return;
    }
    if (changes.isEmpty) {
      showRallyToast(context, l.profileEditNoChanges, icon: Symbols.info_rounded);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(profileEditControllerProvider).save(changes);
      if (!mounted) return;
      showRallyToast(context, l.profileEditSaved, icon: Symbols.save_rounded);
      context.canPop() ? context.pop() : context.go('/me');
    } catch (e) {
      if (!mounted) return;
      final err = toApiException(e);
      final perField = _fieldErrors(err);
      setState(() {});
      showRallyToast(context, perField ? l.profileEditFixErrors : err.message, icon: Symbols.error_rounded);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setPhoneVisible(bool v) async {
    final l = context.l10n;
    try {
      await ref.read(mySettingsProvider.notifier).patch({'phone_visible_to_club': v});
    } catch (e) {
      if (mounted) showRallyToast(context, l.settingsSaveFailed(toApiException(e).message), icon: Symbols.error_rounded);
    }
  }

  Widget _label(String text, {Widget? hint}) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [Expanded(child: Text(text, style: AppText.label.copyWith(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink900))), ?hint]),
      );

  Widget _counter(TextEditingController c, int max) => ValueListenableBuilder(
        valueListenable: c,
        builder: (_, v, _) => Text('${v.text.characters.length}/$max', style: AppText.num(12.5, weight: FontWeight.w500, color: v.text.length >= max * .9 ? AppColors.coral600 : AppColors.muted)),
      );

  /// Server / client error under a field (`full_name`, `birth_date` …).
  Widget _error(String field) {
    final e = _errors[field];
    if (e == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(e, key: Key('profile_edit_error_$field'), style: AppText.small.copyWith(color: AppColors.coral600, fontWeight: FontWeight.w600)),
    );
  }

  static Widget? _noCounter(BuildContext _, {required int currentLength, required bool isFocused, required int? maxLength}) => null;

  Widget _cardHeader(IconData icon, Color bg, Color fg, String title, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: fg),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(title.toUpperCase(), style: AppText.section.copyWith(fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w800, letterSpacing: .28))),
          ?trailing,
        ]),
      );

  Widget _soonChip() => RallyChip(label: context.l10n.settingsSoon, tone: ChipTone.gold);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final async = ref.watch(myProfileProvider);
    final me = async.value;
    if (me == null) {
      return RallyPage(
        appBar: RallyAppBar(kicker: l.profileKicker, title: l.profileEdit, showBack: true),
        children: [
          if (async.hasError)
            ClubErrorView(key: const Key('profile_edit_error'), error: async.error!, onRetry: () => ref.invalidate(myProfileProvider))
          else
            const ClubSkeleton(key: Key('profile_edit_loading')),
        ],
      );
    }
    if (_base == null) _fill(me.details);
    final live = ref.watch(clubLiveModeProvider) == true;
    final d = me.details;
    final rating = me.rating;
    final trend = ref.watch(myEloTrendProvider).value;
    final today = ref.watch(profileTodayProvider).value ?? DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day).subtract(const Duration(days: 1));
    final at = trend?.lastDeltaAt;
    final lastDeltaYesterday = at != null && at.year == yesterday.year && at.month == yesterday.month && at.day == yesterday.day ? trend?.lastDelta : null;
    final phoneVisible = ref.watch(mySettingsProvider).value?.phoneVisibleToClub ?? false;
    Future<void> photo() async {
      if (!live) {
        showRallyToast(context, l.profileEditAvatarSoon, icon: Symbols.photo_camera_rounded);
        return;
      }
      if (_avatarBusy) return;
      final picks = await ref.read(feedImagePickerProvider)(limit: 1);
      if (!context.mounted || picks.isEmpty) return;
      final checked = checkPicks(picks, alreadyPicked: 0);
      if (checked.ok.isEmpty) {
        final (name, why) = checked.rejected.first;
        showRallyToast(context, why == PickRejection.tooBig ? l.feedPhotoTooBig(name) : l.feedPhotoBadType(name), icon: Symbols.error_rounded);
        return;
      }
      setState(() => _avatarBusy = true);
      String? error;
      try {
        await ref.read(feedRepositoryProvider).uploadAvatar(checked.ok.first);
        ref.invalidate(myProfileProvider);
      } on ApiException catch (e) {
        error = e.message.isEmpty ? l.profileEditAvatarFailed : e.message;
      } catch (_) {
        error = l.profileEditAvatarFailed;
      }
      if (!context.mounted) return;
      setState(() => _avatarBusy = false);
      showRallyToast(context, error ?? l.profileEditAvatarUpdated, icon: error == null ? Symbols.check_circle_rounded : Symbols.error_rounded);
    }

    final avatarUrl = live && me.avatarKey != null ? ref.watch(feedAvatarUrlProvider(me.avatarKey)) : null;
    void contact() => context.push('/me/settings/sign-in-methods');
    final sections = <Widget>[
      Column(children: [
        const SizedBox(height: 8),
        // `.av-edit`: 112px avatar over a blurred conic court/lime glow (inset -6, blur 8, opacity .8)
        SizedBox(
          width: 112,
          height: 112,
          child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -6,
            top: -6,
            right: -6,
            bottom: -6,
            child: IgnorePointer(
              child: Opacity(
                opacity: .8,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        startAngle: 0,
                        endAngle: 2 * math.pi,
                        transform: const GradientRotation(110 * math.pi / 180), // CSS "from 200deg" (0deg = up)
                        colors: [AppColors.court600.withValues(alpha: .35), AppColors.lime400.withValues(alpha: .45), AppColors.court600.withValues(alpha: .1), AppColors.court600.withValues(alpha: .35)],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Container(
            width: 112,
            height: 112,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.ink900,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x990B1026), blurRadius: 30, spreadRadius: -14, offset: Offset(0, 16))],
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(fit: StackFit.expand, children: [
              Center(child: Text(me.initials, style: AppText.num(38, color: AppColors.lime400, weight: FontWeight.w700))),
              if (avatarUrl != null)
                Image.network(avatarUrl, key: const Key('profile_edit_avatar_image'), fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink()),
              if (_avatarBusy)
                const ColoredBox(
                  color: Color(0x990B1026),
                  child: Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.lime400))),
                ),
            ]),
          ),
          // Preview (signed out): muted camera badge and "sắp có". Live: court-blue badge that uploads.
          Positioned(
            right: 0,
            bottom: 0,
            child: Semantics(
              button: true,
              label: live ? l.profileEditChangeAvatar : l.profileEditAvatarSoonSemantics,
              child: GestureDetector(
                key: const Key('profile_edit_avatar'),
                onTap: photo,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: live ? AppColors.court600 : AppColors.ink300, shape: BoxShape.circle, border: Border.all(color: AppColors.paper, width: 3)),
                    child: const Icon(Symbols.photo_camera_rounded, size: 18, color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ]),
        ),
        const SizedBox(height: 12),
        ExcludeSemantics(
          child: GestureDetector(
            onTap: photo,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(l.profileEditChangeAvatar, style: AppText.label.copyWith(fontSize: 13.5, color: AppColors.muted)),
              if (!live) ...[const SizedBox(width: 6), _soonChip()],
            ]),
          ),
        ),
      ]),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.badge_rounded, AppColors.court100, AppColors.court600, l.profileEditPersonalInfo, trailing: RallyChip(label: l.profileEditRequiredChip)),
          _label(l.profileEditFullName),
          ValueListenableBuilder(
            valueListenable: _name,
            builder: (_, v, _) {
              final ok = v.text.trim().length >= 2 && _errors['full_name'] == null;
              return TextField(
                key: const Key('profile_edit_full_name'),
                controller: _name,
                maxLength: 50,
                buildCounter: _noCounter,
                style: AppText.bodyStrong,
                decoration: InputDecoration(suffixIcon: Icon(ok ? Symbols.check_circle_rounded : Symbols.error_rounded, fill: 1, size: 20, color: ok ? const Color(0xFF22C55E) : AppColors.coral500)),
              );
            },
          ),
          _error('full_name'),
          const SizedBox(height: 16),
          _label(l.profileEditNickname, hint: _counter(_nick, 20)),
          TextField(key: const Key('profile_edit_display_name'), controller: _nick, maxLength: 20, buildCounter: _noCounter, style: AppText.bodyStrong),
          _error('display_name'),
          const SizedBox(height: 16),
          _label(l.profileEditBio, hint: _counter(_bio, 150)),
          TextField(key: const Key('profile_edit_bio'), controller: _bio, maxLength: 150, buildCounter: _noCounter, minLines: 3, maxLines: 4, style: AppText.body),
          _error('bio'),
          const SizedBox(height: 16),
          _label(l.profileEditBirthday),
          TextField(
            key: const Key('profile_edit_birth_date'),
            controller: _dob,
            keyboardType: TextInputType.datetime,
            style: AppText.num(14.5, weight: FontWeight.w600),
            decoration: InputDecoration(hintText: l.profileEditBirthdayHint, prefixIcon: const Icon(Symbols.calendar_today_rounded, size: 18, color: AppColors.court600)),
          ),
          _error('birth_date'),
          const SizedBox(height: 16),
          _label(l.profileEditGender),
          RichSegmented<String?>(
            items: [SegItem('male', l.profileEditGenderMale), SegItem('female', l.profileEditGenderFemale), SegItem('other', l.commonOther)],
            value: _gender,
            onChanged: (v) => setState(() => _gender = v),
          ),
          _error('gender'),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.sports_tennis_rounded, AppColors.lime100, AppColors.limeText, l.profileEditPlayerProfile),
          Semantics(
            label: l.profileEditEloReadOnlySemantics,
            child: RallyCard(
              tone: CardTone.soft,
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Symbols.lock_rounded, fill: 1, size: 24, color: AppColors.ink700),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l.profileEditEloReadOnlyKicker, style: AppText.micro.copyWith(fontSize: 10.5, height: 14 / 10.5, fontWeight: FontWeight.w700, color: AppColors.muted, letterSpacing: .84)),
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                      Text(rating == null ? l.profileEditNoElo : fmtElo(rating.elo), style: AppText.num(rating == null ? 16 : 24, height: 28 / 24)),
                      if (rating != null && rating.tierName.isNotEmpty) RallyChip(label: rating.tierName, icon: Symbols.military_tech_rounded, tone: ChipTone.gold),
                      if (lastDeltaYesterday != null && lastDeltaYesterday != 0)
                        RallyChip(label: l.profileEditEloYesterday(fmtSigned(lastDeltaYesterday)), tone: lastDeltaYesterday > 0 ? ChipTone.limeSoft : ChipTone.neutral),
                    ]),
                    const SizedBox(height: 2),
                    Text(l.profileEditEloNote, style: AppText.small.copyWith(fontSize: 11.5)),
                  ]),
                ),
              ]),
            ),
          ),
          // UC-02-02 A2: the self-assessed level stays editable until the first ranked game of the season (BR-02-05).
          if (live && d.onboarded && (rating == null || rating.gamesPlayed == 0)) ...[
            const SizedBox(height: 16),
            _label(l.profileEditSelfRating, hint: Text(l.profileEditSelfRatingNote, style: AppText.small)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final lv in OnboardingMock.levels)
                SelectChip(
                  key: Key('profile_edit_level_${lv.elo}'),
                  label: '${lv.title} · ${fmtElo(lv.elo)}',
                  selected: _selfRating == lv.elo,
                  onTap: () => setState(() => _selfRating = lv.elo),
                ),
            ]),
            _error('self_assessed_rating'),
          ],
          const SizedBox(height: 16),
          _label(l.profileEditHand),
          RichSegmented<String?>(
            items: [
              SegItem('right', l.profileEditHandRight, icon: Symbols.front_hand_rounded),
              SegItem('left', l.profileEditHandLeft, icon: Symbols.back_hand_rounded),
            ],
            value: _hand,
            onChanged: (v) => setState(() => _hand = v),
          ),
          const SizedBox(height: 16),
          _label(l.profileEditEvents, hint: Text(l.profileEditMultiHint, style: AppText.small)),
          _multi({..._eventLabels, for (final e in _events) e: _eventLabels[e] ?? e}, _events, Symbols.check_rounded),
          _error('events'),
          const SizedBox(height: 16),
          _label(l.profileEditAreas, hint: Text(l.profileEditMultiHint, style: AppText.small)),
          _multi({..._areaLabels, for (final a in _areas) a: _areaLabels[a] ?? a}, _areas, Symbols.location_on_rounded, max: OnboardingMock.maxAreas),
          _error('areas'),
          const SizedBox(height: 16),
          _label(l.profileEditRacket, hint: _counter(_racket, 40)),
          TextField(key: const Key('profile_edit_racket'), controller: _racket, maxLength: 40, buildCounter: _noCounter, style: AppText.bodyStrong, decoration: const InputDecoration(prefixIcon: Icon(Symbols.sports_tennis_rounded, size: 18, color: AppColors.court600))),
          _error('racket'),
        ]),
      ),
      RallyCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _cardHeader(Symbols.shield_person_rounded, AppColors.ink100, AppColors.ink700, l.profileEditContactPrivacy),
          _label(l.profileEditPhone),
          _readOnly(
            Row(children: [
              const Icon(Symbols.smartphone_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 8),
              Flexible(
                child: d.phoneMasked == null
                    ? Text(l.profileEditPhoneMissing, style: AppText.small, overflow: TextOverflow.ellipsis)
                    : Text(d.phoneMasked!, key: const Key('profile_edit_phone'), style: AppText.num(14.5, weight: FontWeight.w600)),
              ),
            ]),
            d.phoneMasked == null
                ? _link(l.profileEditAddContact, contact)
                : Container(
                    height: 24,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(color: const Color(0xFFE0F7F1), borderRadius: BorderRadius.circular(99)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Symbols.verified_rounded, fill: 1, size: 14, color: Color(0xFF0E8C6B)),
                      const SizedBox(width: 4),
                      Text(l.profileEditVerified, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: const Color(0xFF0E8C6B))),
                    ]),
                  ),
          ),
          const SizedBox(height: 16),
          _label(l.profileEditEmail),
          _readOnly(
            Row(children: [
              const Icon(Symbols.mail_rounded, size: 18, color: AppColors.muted),
              const SizedBox(width: 8),
              Flexible(
                child: d.email == null
                    ? Text(l.profileEditEmailMissing, style: AppText.small, overflow: TextOverflow.ellipsis)
                    : Text(d.email!, key: const Key('profile_edit_email'), style: AppText.bodyStrong.copyWith(fontSize: 14.5, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
              ),
            ]),
            d.email == null
                ? _link(l.profileEditAddContact, contact)
                : d.emailVerified
                    ? Text(l.profileEditVerified, style: AppText.smallStrong.copyWith(fontSize: 11.5, color: const Color(0xFF0E8C6B)))
                    // Live: an email is verified by an OTP on "Phương thức đăng nhập" (UC-01-07).
                    : _link(l.profileEditVerify, live ? contact : () => showRallyToast(context, l.profileEditVerifyEmailSent(d.email!), icon: Symbols.mail_rounded)),
          ),
          const SizedBox(height: 16),
          RallyCard(
            tone: CardTone.soft,
            padding: const EdgeInsets.all(14),
            onTap: () => _setPhoneVisible(!phoneVisible),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.profileEditShowPhone, style: AppText.label.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(
                    live
                        ? (phoneVisible ? l.profileEditShowPhoneOnLive : l.profileEditShowPhoneOffLive)
                        : (phoneVisible ? l.profileEditShowPhoneOn : l.profileEditShowPhoneOff),
                    style: AppText.small,
                  ),
                ]),
              ),
              RallyToggle(key: const Key('profile_edit_phone_visible'), value: phoneVisible, onChanged: _setPhoneVisible),
            ]),
          ),
        ]),
      ),
    ];
    return RallyPage(
      appBar: RallyAppBar(
        kicker: l.profileKicker,
        title: l.profileEdit,
        showBack: true,
        actions: [
          PressScale(
            onTap: _saving ? null : _save,
            child: Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: Text(l.commonSave, style: AppText.label.copyWith(fontSize: 14, fontWeight: FontWeight.w800, color: _saving ? AppColors.muted : AppColors.court600)),
            ),
          ),
        ],
      ),
      bottomBar: ActionBar(children: [
        Expanded(child: RallyButton(key: const Key('profile_edit_save'), label: l.profileEditSaveChanges, icon: Symbols.save_rounded, size: ButtonSize.lg, loading: _saving, onPressed: _saving ? null : _save)),
      ]),
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * i).fadeIn(duration: 500.ms, curve: AppMotion.easeOut).slideY(begin: .08, end: 0, duration: 600.ms, curve: AppMotion.easeOut),
      ],
    );
  }

  Widget _link(String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Text(label, style: AppText.label.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.court600)),
        ),
      );

  /// [options]: API code → label.
  Widget _multi(Map<String, String> options, Set<String> selected, IconData icon, {int? max}) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options.entries)
          SelectChip(
            label: o.value,
            icon: icon,
            selected: selected.contains(o.key),
            onTap: () => setState(() {
              if (selected.contains(o.key)) {
                selected.remove(o.key);
              } else if (max == null || selected.length < max) {
                selected.add(o.key);
              }
            }),
          ),
      ]);

  Widget _readOnly(Widget left, Widget right) => Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: AppColors.paper, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [Expanded(child: left), right]),
      );
}
