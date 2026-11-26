// My settings (F02 UC-02-05 / UC-02-06). Contract: badmintonhub-be/openapi.json `SettingsOut` / `SettingsPatch`.

/// Allowed `notify.remind_before_min` values (BR-02-19).
const remindChoices = [30, 60, 120, 240];

class QuietHours {
  const QuietHours({this.enabled = true, this.start = '22:00', this.end = '06:00'});

  /// `start` > `end` wraps over midnight (22:00 → 06:00, F11 BR-11-06).
  final bool enabled;
  final String start, end;

  factory QuietHours.fromJson(Map<String, dynamic> j) =>
      QuietHours(enabled: j['enabled'] as bool? ?? true, start: j['start'] as String? ?? '22:00', end: j['end'] as String? ?? '06:00');

  Map<String, dynamic> toJson() => {'enabled': enabled, 'start': start, 'end': end};

  QuietHours copyWith({bool? enabled, String? start, String? end}) =>
      QuietHours(enabled: enabled ?? this.enabled, start: start ?? this.start, end: end ?? this.end);
}

/// Push flags per notification category. `club` and `system` cannot be turned off in the MVP (BR-02-17).
class NotifyPrefs {
  const NotifyPrefs({
    this.session = true,
    this.match = true,
    this.fund = true,
    this.social = false,
    this.remindBeforeMin = 120,
    this.quietHours = const QuietHours(),
  });
  final bool session, match, fund, social;
  final int remindBeforeMin;
  final QuietHours quietHours;

  /// The three UI groups (BR-02-17): Buổi & trận = session + match; Quỹ = fund; Bảng tin = social.
  bool get sessionsGroup => session && match;
  int get enabledGroups => [sessionsGroup, fund, social].where((e) => e).length;
  bool get anyOn => enabledGroups > 0;

  factory NotifyPrefs.fromJson(Map<String, dynamic> j) => NotifyPrefs(
    session: j['session'] as bool? ?? true,
    match: j['match'] as bool? ?? true,
    fund: j['fund'] as bool? ?? true,
    social: j['social'] as bool? ?? false,
    remindBeforeMin: (j['remind_before_min'] as num?)?.toInt() ?? 120,
    quietHours: j['quiet_hours'] is Map ? QuietHours.fromJson(Map<String, dynamic>.from(j['quiet_hours'] as Map)) : const QuietHours(),
  );

  NotifyPrefs copyWith({bool? session, bool? match, bool? fund, bool? social, int? remindBeforeMin, QuietHours? quietHours}) => NotifyPrefs(
    session: session ?? this.session,
    match: match ?? this.match,
    fund: fund ?? this.fund,
    social: social ?? this.social,
    remindBeforeMin: remindBeforeMin ?? this.remindBeforeMin,
    quietHours: quietHours ?? this.quietHours,
  );
}

class UserSettings {
  const UserSettings({
    this.notify = const NotifyPrefs(),
    this.eloVisibility = 'club_members',
    this.searchable = true,
    this.invitePolicy = 'anyone',
    this.language = 'vi',
    this.theme = 'light',
    this.phoneVisibleToClub = false,
  });
  final NotifyPrefs notify;

  /// `public` | `club_members` | `private` (BR-02-15).
  final String eloVisibility;
  final bool searchable;

  /// `anyone` | `club_members` | `nobody` (BR-02-14).
  final String invitePolicy;

  /// Only `vi` in the MVP.
  final String language;

  /// `light` | `system`.
  final String theme;
  final bool phoneVisibleToClub;

  factory UserSettings.fromJson(Map<String, dynamic> j) => UserSettings(
    notify: j['notify'] is Map ? NotifyPrefs.fromJson(Map<String, dynamic>.from(j['notify'] as Map)) : const NotifyPrefs(),
    eloVisibility: j['elo_visibility'] as String? ?? 'club_members',
    searchable: j['searchable'] as bool? ?? true,
    invitePolicy: j['invite_policy'] as String? ?? 'anyone',
    language: j['language'] as String? ?? 'vi',
    theme: j['theme'] as String? ?? 'light',
    phoneVisibleToClub: j['phone_visible_to_club'] as bool? ?? false,
  );

  UserSettings copyWith({
    NotifyPrefs? notify,
    String? eloVisibility,
    bool? searchable,
    String? invitePolicy,
    String? language,
    String? theme,
    bool? phoneVisibleToClub,
  }) => UserSettings(
    notify: notify ?? this.notify,
    eloVisibility: eloVisibility ?? this.eloVisibility,
    searchable: searchable ?? this.searchable,
    invitePolicy: invitePolicy ?? this.invitePolicy,
    language: language ?? this.language,
    theme: theme ?? this.theme,
    phoneVisibleToClub: phoneVisibleToClub ?? this.phoneVisibleToClub,
  );

  /// Applies a `SettingsPatch` body locally (the optimistic value shown before the server answers).
  UserSettings applyPatch(Map<String, dynamic> patch) {
    var n = notify;
    final np = patch['notify'];
    if (np is Map) {
      final q = np['quiet_hours'];
      n = n.copyWith(
        session: np['session'] as bool?,
        match: np['match'] as bool?,
        fund: np['fund'] as bool?,
        social: np['social'] as bool?,
        remindBeforeMin: (np['remind_before_min'] as num?)?.toInt(),
        quietHours: q is Map ? n.quietHours.copyWith(enabled: q['enabled'] as bool?, start: q['start'] as String?, end: q['end'] as String?) : null,
      );
    }
    return copyWith(
      notify: n,
      eloVisibility: patch['elo_visibility'] as String?,
      searchable: patch['searchable'] as bool?,
      invitePolicy: patch['invite_policy'] as String?,
      language: patch['language'] as String?,
      theme: patch['theme'] as String?,
      phoneVisibleToClub: patch['phone_visible_to_club'] as bool?,
    );
  }
}
