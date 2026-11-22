// Repository + provider tests for the club area against a scripted Dio adapter.
import 'package:badminton_hub/features/admin/data/admin_api.dart';
import 'package:badminton_hub/features/admin/data/admin_models.dart';
import 'package:badminton_hub/features/admin/data/admin_mock.dart';
import 'package:badminton_hub/features/admin/data/admin_providers.dart';
import 'package:badminton_hub/features/auth/data/auth_models.dart';
import 'package:badminton_hub/features/club/data/club_api.dart';
import 'package:badminton_hub/features/club/data/club_mock.dart';
import 'package:badminton_hub/features/club/data/club_models.dart';
import 'package:badminton_hub/features/club/data/club_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'club_test_utils.dart';

void main() {
  group('ClubRepository', () {
    test('createClub: POST /clubs with an Idempotency-Key and the mapped draft; returns the club + its invite code', () async {
      final a = ScriptedAdapter(
        (o) => (
          201,
          {
            ...clubJson(),
            'invite': {'id': 'inv-1', 'code': 'HD7K2Q', 'expires_at': null, 'requires_approval': true},
          },
        ),
      );
      final repo = ClubRepository(scriptedDio(a));
      final r = await repo.createClub(
        const ClubDraft(
          name: 'CLB Cầu Lông Hà Đông',
          monogram: 'HĐ',
          color: '#1F4FFF',
          joinMode: JoinMode.approve,
          listed: true,
          monthlyDues: 100000,
          eloMin: 1200,
          eloMax: 1600,
          schedules: [(2, '19:30'), (4, '19:30')],
        ),
        idempotencyKey: 'idem-1',
      );
      final call = a.to('POST', '/clubs').single;
      expect(call.headers['Idempotency-Key'], 'idem-1');
      final body = call.data as Map;
      expect(body['join_mode'], 'approval');
      expect(body['schedules'], [
        {'weekday': 2, 'start_time': '19:30'},
        {'weekday': 4, 'start_time': '19:30'},
      ]);
      expect(body.containsKey('home_venue_id'), isFalse);
      expect(r.club.id, clubId);
      expect(r.club.version, 3);
      expect(r.club.days, {'T3': '19:30', 'T5': '19:30'});
      expect(r.inviteCode, 'HD7K2Q');
    });

    test('createClub: each call gets a fresh key when none is given', () async {
      final a = ScriptedAdapter(
        (o) => (
          201,
          {
            ...clubJson(),
            'invite': {'id': 'i', 'code': 'C', 'expires_at': null, 'requires_approval': false},
          },
        ),
      );
      final repo = ClubRepository(scriptedDio(a));
      const d = ClubDraft(name: 'Abc', monogram: 'A', color: '#000000', joinMode: JoinMode.open, listed: true, monthlyDues: 0);
      await repo.createClub(d);
      await repo.createClub(d);
      final keys = a.calls.map((c) => c.headers['Idempotency-Key']).toSet();
      expect(keys.length, 2);
    });

    test('join via code: preview → accept with Idempotency-Key + message; business errors surface as ApiException codes', () async {
      var attempt = 0;
      final a = ScriptedAdapter((o) {
        if (o.method == 'GET' && o.path == '/invites/HD7K2Q') {
          return (
            200,
            {
              'code': 'HD7K2Q',
              'target_type': 'club',
              'status': 'active',
              'inviter': {'name': 'Minh Hoàng', 'role': 'chairman'},
              'me': {'is_member': false, 'pending_request': false, 'rating': 1385},
              'club': {
                'id': clubId,
                'name': 'CLB Cầu Lông Hà Đông',
                'monogram': 'HĐ',
                'color': '#1F4FFF',
                'area_code': null,
                'join_mode': 'approval',
                'requires_approval': true,
                'member_count': 12,
                'elo_avg': 1350,
              },
            },
          );
        }
        if (o.path == '/invites/HD7K2Q/accept') {
          attempt++;
          return attempt == 1
              ? (200, {'result': 'requested', 'target_type': 'club', 'club_id': clubId, 'join_request_id': 'jr-9'})
              : err(409, 'JOIN_REQUEST_EXISTS', 'Bạn đã gửi yêu cầu vào CLB này.');
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      final repo = ClubRepository(scriptedDio(a));
      final preview = await repo.invitePreview('HD7K2Q');
      final info = joinInfoFromJson(preview, const {});
      expect(info.clubId, clubId);
      expect(info.mode, JoinMode.approve);
      expect(info.myRating, 1385);

      final (outcome, cid, rid) = await repo.acceptInvite('HD7K2Q', message: 'Cho em vào', idempotencyKey: 'k-1');
      expect(outcome, JoinOutcome.requested);
      expect((cid, rid), (clubId, 'jr-9'));
      final call = a.to('POST', '/invites/HD7K2Q/accept').first;
      expect(call.headers['Idempotency-Key'], 'k-1');
      expect((call.data as Map)['message'], 'Cho em vào');

      await expectLater(repo.acceptInvite('HD7K2Q', idempotencyKey: 'k-2'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'JOIN_REQUEST_EXISTS')));
    });

    test('remove member: 403 STEP_UP_REQUIRED (purpose in details) → step-up start/complete → retry with X-Step-Up-Token', () async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/clubs/$clubId/members/$memberId:remove') {
          return o.headers['X-Step-Up-Token'] == 'tok-1'
              ? (204, null)
              : err(403, 'STEP_UP_REQUIRED', 'Hành động này cần xác thực lại.', {'purpose': 'members.remove'});
        }
        if (o.path == '/me/step-up') {
          return (
            201,
            {
              'challenge_id': 'ch-1',
              'masked_phone': '+84 •••• 678',
              'resend_after_s': 60,
              'expires_at': '2026-11-22T10:05:00Z',
              'methods': ['otp'],
              'debug_code': '123456',
            },
          );
        }
        if (o.path == '/me/step-up/ch-1:complete') {
          return (o.data as Map)['otp'] == '123456' ? (200, {'step_up_token': 'tok-1', 'expires_in': 300}) : err(400, 'OTP_INVALID', 'Mã không đúng.');
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      final repo = ClubRepository(scriptedDio(a));
      ApiException? first;
      try {
        await repo.removeMember(clubId, memberId, reason: 'Vắng mặt nhiều');
      } on ApiException catch (e) {
        first = e;
      }
      expect(first?.code, 'STEP_UP_REQUIRED');
      expect(first?.details['purpose'], 'members.remove');
      final ch = await repo.startStepUp('members.remove', clubId: clubId);
      expect((a.to('POST', '/me/step-up').single.data as Map), {'purpose': 'members.remove', 'club_id': clubId});
      expect(ch.debugCode, '123456');
      await expectLater(repo.completeStepUp(ch.challengeId, '000000'), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'OTP_INVALID')));
      final token = await repo.completeStepUp(ch.challengeId, '123456');
      await repo.removeMember(clubId, memberId, reason: 'Vắng mặt nhiều', stepUpToken: token);
      final calls = a.to('POST', '/clubs/$clubId/members/$memberId:remove').toList();
      expect(calls, hasLength(2));
      expect(calls.first.headers.containsKey('X-Step-Up-Token'), isFalse);
      expect(calls.last.headers['X-Step-Up-Token'], 'tok-1');
      expect(calls.last.data, {'reason': 'Vắng mặt nhiều', 'ban': false});
    });

    test('PATCH /clubs/{id} sends If-Match with the version; 412 VERSION_CONFLICT surfaces', () async {
      final a = ScriptedAdapter(
        (o) => o.headers['If-Match'] == '3'
            ? (200, clubJson(version: 4))
            : err(412, 'VERSION_CONFLICT', 'Dữ liệu vừa được người khác cập nhật.', {'current_version': 4}),
      );
      final repo = ClubRepository(scriptedDio(a));
      final next = await repo.patchClub(clubId, version: 3, body: {'join_mode': 'open'});
      expect(next.version, 4);
      await expectLater(repo.patchClub(clubId, version: 3 - 1, body: {}), throwsA(isA<ApiException>().having((e) => e.status, 'status', 412)));
    });

    test('members: cursor paging + mapping', () async {
      final a = ScriptedAdapter((o) {
        final cursor = o.queryParameters['cursor'];
        return cursor == null
            ? (
                200,
                {
                  'items': [memberJson('m1', 'Minh Hoàng', role: 'chairman', rating: 1612), memberJson('m2', 'Lê Quốc Anh', restricted: true)],
                  'next_cursor': 'c2',
                },
              )
            : (
                200,
                {
                  'items': [memberJson('m3', 'Văn Đức', me: true)],
                  'next_cursor': null,
                },
              );
      });
      final repo = ClubRepository(scriptedDio(a));
      final (p1, next) = await repo.members(clubId);
      expect(p1.map((m) => m.player.name), ['Minh Hoàng', 'Lê Quốc Anh']);
      expect(p1.first.player.role.name, 'chairman');
      expect(p1.first.player.initials, 'MH');
      expect(p1[1].restricted, isTrue);
      expect(next, 'c2');
      final (p2, end) = await repo.members(clubId, cursor: next);
      expect(p2.single.player.isMe, isTrue);
      expect(end, isNull);
      expect(a.calls.first.queryParameters, {'filter': 'all', 'limit': 50});
    });
  });

  group('AdminRepository', () {
    test('PUT access: If-Match + step-up token; first call answers STEP_UP_REQUIRED with roles.assign', () async {
      final a = ScriptedAdapter((o) {
        if (o.headers['If-Match'] != '5') return err(412, 'VERSION_CONFLICT', 'stale');
        if (o.headers['X-Step-Up-Token'] == null) return err(403, 'STEP_UP_REQUIRED', 'Hành động này cần xác thực lại.', {'purpose': 'roles.assign'});
        return (200, accessJson(role: 'treasurer', version: 6, scope: {'approval_limit': 2000000}));
      });
      final repo = AdminRepository(scriptedDio(a));
      final cur = AccessView.fromJson(accessJson());
      expect(cur.locks.keys, [AccessRole.chairman]);
      final body = accessPutBody(role: AccessRole.treasurer, limit: 2000000, scaleIndex: 0, eloAdj: false);
      expect(body, {
        'role': 'treasurer',
        'scope': {'approval_limit': 2000000},
      });
      await expectLater(
        repo.putAccess(clubId, memberId, version: cur.version, body: body),
        throwsA(isA<ApiException>().having((e) => e.details['purpose'], 'purpose', 'roles.assign')),
      );
      final saved = AccessView.fromJson(await repo.putAccess(clubId, memberId, version: cur.version, body: body, stepUpToken: 'tok'));
      expect(saved.member.role, AccessRole.treasurer);
      expect(saved.member.limit, 2000000);
      expect(saved.version, 6);
      await expectLater(
        repo.putAccess(clubId, memberId, version: 4, body: body, stepUpToken: 'tok'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'VERSION_CONFLICT')),
      );
    });

    test('audit logs: cursor + entry mapping; verify', () async {
      final a = ScriptedAdapter((o) {
        if (o.path.endsWith('/verify')) return (200, {'valid': true, 'checked': 12, 'broken_at_seq': null});
        return (
          200,
          {
            'items': [auditJson(12), auditJson(11, action: 'member.join')],
            'next_cursor': 'n',
          },
        );
      });
      final repo = AdminRepository(scriptedDio(a));
      final (items, next) = await repo.auditLogs(clubId);
      expect(items.first.code, 'AUD-12');
      expect(items.first.after?['approval_limit'], 2000000);
      expect(next, 'n');
      final v = await repo.verifyAudit(clubId, toSeq: 12);
      expect(v.valid, isTrue);
      expect(a.calls.last.data, {'to_seq': 12});
    });
  });

  group('providers', () {
    test('signed out → preview mock, no HTTP', () async {
      final a = ScriptedAdapter((o) => err(500, 'X', 'should not be called'));
      final c = ProviderContainer(overrides: signedOut(a).cast());
      addTearDown(c.dispose);
      final clubs = await c.read(myClubListProvider.future);
      expect(clubs.clubs.map((x) => x.id), ['smashers-q7', 'pmh', 'it-sg']);
      expect(clubs.pending.single.name, ClubMock.pending.single.name);
      final invite = await c.read(invitePreviewProvider('q7smsh').future);
      expect(invite.info?.name, 'CLB Smashers Q7');
      expect(a.calls, isEmpty);
    });

    test('signed in → GET /me/clubs + /me/club-requests mapped', () async {
      final a = ScriptedAdapter((o) {
        if (o.path == '/me/clubs') {
          return (
            200,
            {
              'items': [myClubJson(), myClubJson(id: 'c2', name: 'Kèo trưa', role: 'member', primary: false)],
              'joined': 1,
              'managed': 1,
              'primary_club_id': clubId,
              'total': 2,
            },
          );
        }
        if (o.path == '/me/club-requests') {
          return (
            200,
            {
              'join_requests': [
                {
                  'request': joinRequestJson(id: 'jr-2'),
                  'club': {'id': 'c3', 'name': 'CLB Rạch Miễu', 'monogram': 'RM', 'color': null, 'member_count': 30, 'join_mode': 'approval'},
                },
              ],
              'invitations': <Object>[],
            },
          );
        }
        return err(404, 'NOT_FOUND', 'x');
      });
      final c = ProviderContainer(overrides: signedIn(a).cast());
      addTearDown(c.dispose);
      final d = await c.read(myClubListProvider.future);
      expect(d.clubs.map((x) => (x.name, x.manages)), [('CLB Cầu Lông Hà Đông', true), ('Kèo trưa', false)]);
      expect(d.primaryId, clubId);
      expect(d.clubs.first.days, {'T3': '19:30', 'T5': '19:30'});
      expect(d.clubs.first.fund, isNull); // TODO(api) F08
      expect(d.pending.single.clubId, 'c3');
    });

    test('invite preview: 410 → expired, 404 → unknown code', () async {
      final a = ScriptedAdapter(
        (o) => o.path == '/invites/OLD111'
            ? err(410, 'INVITE_EXPIRED', 'Mã đã hết hạn.', {'reason': 'expired'})
            : err(404, 'INVITE_NOT_FOUND', 'Không tìm thấy mã.'),
      );
      final c = ProviderContainer(overrides: signedIn(a).cast());
      addTearDown(c.dispose);
      final old = await c.read(invitePreviewProvider('OLD111').future);
      expect((old.info, old.expired), (null, true));
      final none = await c.read(invitePreviewProvider('NOPE22').future);
      expect((none.info, none.expired), (null, false));
    });

    test('audit log preview returns the CANON timeline', () async {
      final c = ProviderContainer(overrides: signedOut(ScriptedAdapter((o) => (500, null))).cast());
      addTearDown(c.dispose);
      final log = await c.read(auditLogStateProvider('smashers-q7').future);
      expect(log.live, isFalse);
      expect(log.mockDays, same(AdminMock.log));
      expect(await c.read(memberAccessProvider(('smashers-q7', 'ln')).future), isNull);
    });
  });

  test('helpers: palette, initials, schedules', () {
    expect(initialsOf('Lê Quốc Anh'), 'QA');
    expect(initialsOf('Phúc'), 'PH');
    expect(paletteOf(hexOfPalette(MonoPalettes.gold)), same(MonoPalettes.gold));
    expect(paletteOf('#123456').bg.toARGB32(), 0xFF123456);
    expect(scheduleText({'T2': '06:00', 'T4': '06:00'}), ('T2 · T4', '06:00'));
    expect(scheduleText({'T3': '19:30', 'CN': '08:00'}).$2, isNull);
    expect(newIdempotencyKey(), isNot(newIdempotencyKey()));
  });
}
