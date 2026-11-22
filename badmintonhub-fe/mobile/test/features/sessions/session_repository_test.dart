import 'package:badminton_hub/features/explore/data/venue_api.dart';
import 'package:badminton_hub/features/invite/data/invite_api.dart';
import 'package:badminton_hub/features/invite/data/invite_mock.dart';
import 'package:badminton_hub/features/sessions/data/api_error.dart';
import 'package:badminton_hub/features/sessions/data/session_api.dart';
import 'package:badminton_hub/features/sessions/data/session_models.dart';
import 'package:badminton_hub/features/sessions/data/sessions_mock.dart';
import 'package:badminton_hub/features/sessions/data/sessions_providers.dart';
import 'package:flutter_test/flutter_test.dart';

import 'harness.dart';

void main() {
  group('SessionRepository', () {
    test('register → slot, then full → waitlist, then SESSION_FULL with details; one Idempotency-Key per call', () async {
      var n = 0;
      final a = ScriptedAdapter((o) {
        if (o.method == 'POST' && o.path == '/sessions/s1/registrations') {
          n++;
          if (n == 1) return (201, regJson(slot: 8));
          if (n == 2) return (201, regJson(id: 'r2', status: 'waitlisted', slot: null, waitPos: 1));
          return err(409, 'SESSION_FULL', 'Buổi đã đủ 8/8 người.', {'capacity': 8, 'waitlist_available': false});
        }
        return (404, null);
      });
      final repo = SessionRepository(dioWith(a), meId: 'u-me');

      final first = await repo.register('s1');
      expect(first.status, RegStatus.registered);
      expect(first.slotNo, 8);
      expect(first.me, isTrue);

      final second = await repo.register('s1');
      expect(second.status, RegStatus.waitlisted);
      expect(second.waitlistPos, 1);
      expect(RegisterOutcome(second).waitlisted, isTrue);

      await expectLater(
        repo.register('s1'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.code, 'code', 'SESSION_FULL')
              .having((e) => e.details['waitlist_available'], 'waitlist_available', false)
              .having((e) => e.message, 'message', contains('8/8')),
        ),
      );

      final keys = [for (final o in a.hits('POST', '/sessions/s1/registrations')) o.headers['Idempotency-Key'] as String?];
      expect(keys, everyElement(isNotNull));
      expect(keys.toSet(), hasLength(3), reason: 'a fresh key per intent');
    });

    test('controller reuses the Idempotency-Key after a network failure, then updates optimistically', () async {
      var posts = 0;
      final a = ScriptedAdapter((o) {
        final p = '${o.method} ${o.path}';
        if (p == 'GET /sessions/s1') return (200, sessionJson(detail: true, registered: 7));
        if (p == 'GET /sessions/s1/registrations') return (200, [regJson(id: 'r9', userId: 'u9', name: 'Hải Nam', slot: 1)]);
        if (p == 'POST /sessions/s1/registrations') {
          posts++;
          return posts == 1 ? (-1, null) : (201, regJson(slot: 8));
        }
        return (404, null);
      });
      final c = containerFor(a);
      await c.read(sessionDetailProvider('s1').future);
      final ctl = c.read(sessionDetailProvider('s1').notifier);

      await expectLater(ctl.register(), throwsA(isA<ApiException>().having((e) => e.isNetwork, 'network', isTrue)));
      final out = await ctl.register();
      expect(out.registration.slotNo, 8);
      final keys = [for (final o in a.hits('POST', '/sessions/s1/registrations')) o.headers['Idempotency-Key']];
      expect(keys, hasLength(2));
      expect(keys[0], keys[1], reason: 'retry after NETWORK must not double-book');

      final d = c.read(sessionDetailProvider('s1')).requireValue;
      expect(d.mine?.slotNo, 8);
      expect(d.session.registeredCount, 8);
      expect(d.slots.map((r) => r.slotNo), containsAll([1, 8]));
    });

    test('cancel: DELETE /registrations/me returns the waiver; CANCEL_TOO_LATE surfaces the server message', () async {
      var late = false;
      final a = ScriptedAdapter((o) {
        if (o.method == 'DELETE' && o.path == '/sessions/s1/registrations/me') {
          return late ? err(409, 'CANCEL_TOO_LATE', 'Buổi đã bắt đầu, hãy liên hệ Ban chuyên môn.') : (200, regJson(status: 'cancelled', waived: false));
        }
        return (404, null);
      });
      final repo = SessionRepository(dioWith(a), meId: 'u-me');
      final r = await repo.cancelMine('s1');
      expect(r.status, RegStatus.cancelled);
      expect(r.cancelFeeWaived, isFalse);
      late = true;
      await expectLater(repo.cancelMine('s1'), throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('Ban chuyên môn'))));
    });

    test('my sessions: query window + mapping to calendar cards', () async {
      final now = DateTime.now();
      final a = ScriptedAdapter((o) {
        if (o.path == '/me/sessions') {
          return (
            200,
            [
              sessionJson(id: 'mine', start: now.add(const Duration(hours: 2)), mine: regJson(slot: 4)),
              sessionJson(id: 'full', start: now.add(const Duration(hours: 4)), registered: 8),
              sessionJson(id: 'open', start: now.add(const Duration(hours: 6)), audience: 'public'),
              sessionJson(id: 'past', start: now.subtract(const Duration(hours: 5))),
            ],
          );
        }
        return (404, null);
      });
      final repo = SessionRepository(dioWith(a), meId: 'u-me');
      final list = await repo.mySessions(from: DateTime(2026, 11, 2), to: DateTime(2026, 11, 8), filter: 'registered');
      final q = a.calls.single.queryParameters;
      expect(q['from'], '2026-11-02');
      expect(q['to'], '2026-11-08');
      expect(q['filter'], 'registered');
      final kinds = {for (final s in list) s.id: calSessionOf(s).kind};
      expect(kinds, {'mine': CalKind.mine, 'full': CalKind.full, 'open': CalKind.open, 'past': CalKind.past});
      expect(calSessionOf(list.first).slotNo, 4);
      expect(list.first.courtNumbers, '1 & 2');
    });

    test('PATCH sends If-Match with the version; create posts the documented body', () async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'PATCH') return (200, sessionJson(detail: true));
        if (o.method == 'POST' && o.path == '/clubs/c1/sessions') return (201, sessionJson(id: 'new', detail: true));
        return (404, null);
      });
      final repo = SessionRepository(dioWith(a));
      await repo.patch('s1', {'title': 'x'}, version: 3);
      expect(a.calls.last.headers['If-Match'], '"3"');
      final created = await repo.create(
        'c1',
        SessionCreateInput(
          title: 'T',
          venueId: 'v1',
          courtIds: const ['ct1'],
          start: DateTime.utc(2026, 11, 20, 12),
          end: DateTime.utc(2026, 11, 20, 14),
          rrule: 'FREQ=WEEKLY;BYDAY=FR',
        ),
      );
      expect(created.id, 'new');
      final body = a.calls.last.data as Map;
      expect(body['venue_id'], 'v1');
      expect(body['court_ids'], ['ct1']);
      expect(body['start_at'], '2026-11-20T12:00:00.000Z');
      expect(body['rrule'], 'FREQ=WEEKLY;BYDAY=FR');
      expect(body.containsKey('elo_min'), isFalse, reason: 'null fields are omitted');
    });
  });

  group('InviteRepository', () {
    test('accept sends Idempotency-Key + occurrence_date and parses the result', () async {
      final a = ScriptedAdapter((o) {
        if (o.method == 'POST' && o.path == '/invites/ABCDEF/accept') {
          return (
            200,
            {
              'result': 'registered',
              'target_type': 'session',
              'session_id': 's1',
              'club_id': 'c1',
              'registration': regJson(slot: 6),
              'join_request_id': null,
              'member_id': null,
            },
          );
        }
        return (404, null);
      });
      final repo = InviteRepository(dioWith(a));
      final r = await repo.accept('ABCDEF', idempotencyKey: 'key-1', occurrenceDate: '2026-11-20');
      expect(r.result, 'registered');
      expect(r.registration?.slotNo, 6);
      final o = a.calls.single;
      expect(o.headers['Idempotency-Key'], 'key-1');
      expect((o.data as Map)['occurrence_date'], '2026-11-20');
    });

    test('preview: INVITE_EXPIRED surfaces as ApiException; signed-out demo codes stay mock', () async {
      final a = ScriptedAdapter((o) => err(410, 'INVITE_EXPIRED', 'Mã đã hết hạn.', {'reason': 'expired'}));
      final c = containerFor(a, signedIn: false);
      expect(await c.read(invitePreviewProvider('8QXK2M').future), isNull);
      expect(a.calls, isEmpty);
      await expectLater(c.read(invitePreviewProvider('ZZZZZZ').future), throwsA(isA<ApiException>().having((e) => e.code, 'code', 'INVITE_EXPIRED')));
    });

    test('resolver: server preview names the target; unreachable server falls back to CANON codes', () async {
      var offline = false;
      final a = ScriptedAdapter((o) {
        if (offline) return (-1, null);
        if (o.path == '/invites/ABCDEF') return (200, invitePreviewJson());
        return err(404, 'INVITE_NOT_FOUND', 'Không tìm thấy mã.');
      });
      final c = containerFor(a);
      final resolve = c.read(inviteResolverProvider);
      final t = await resolve('abc-def');
      expect(t?.kind, InviteKind.session);
      expect(t?.path, '/s/ABCDEF');
      expect(t?.name, 'Giao lưu tối Thứ 5');
      expect(await resolve('ZZZZZZ'), isNull);
      offline = true;
      expect((await resolve('Q7SMSH'))?.path, '/c/Q7SMSH');
    });
  });

  group('parseInviteLink (BR-10-19)', () {
    test('accepts only https://smashclub.app/s|c/<code>', () {
      expect(parseInviteLink('https://smashclub.app/s/8QXK2M'), (kind: InviteKind.session, code: '8QXK2M'));
      expect(parseInviteLink('https://smashclub.app/c/q7smsh'), (kind: InviteKind.club, code: 'Q7SMSH'));
      expect(parseInviteLink('https://smashclub.app/s/8QXK2M?utm=zalo'), isNotNull);
      for (final bad in [
        'http://smashclub.app/s/8QXK2M',
        'https://evil.app/s/8QXK2M',
        'https://smashclub.app.evil.com/s/8QXK2M',
        'https://smashclub.app/x/8QXK2M',
        'https://smashclub.app/s/8QXK20', // 0 is not in the alphabet
        '8QXK2M',
      ]) {
        expect(parseInviteLink(bad), isNull, reason: bad);
      }
      expect(normalizeInviteCode(' 8qx-k2m '), '8QXK2M');
      expect(normalizeInviteCode('IO0101'), isNull);
    });
  });

  group('VenueRepository', () {
    test('venues near: sends near=lat,lng, parses the cursor page and peak window', () async {
      final a = ScriptedAdapter((o) {
        if (o.path != '/venues') return (404, null);
        final items = [venueJson(), venueJson(id: 'v2', name: 'Sân B', distance: 4300)];
        return (200, {'items': items, 'next_cursor': 'cur2'});
      });
      final repo = VenueRepository(dioWith(a));
      final page = await repo.search(near: (lat: 10.7385, lng: 106.719), q: 'hoà');
      final q = a.calls.single.queryParameters;
      expect(q['near'], '10.7385,106.719');
      expect(q['q'], 'hoà');
      expect(page.nextCursor, 'cur2');
      expect(page.items, hasLength(2));
      final v = page.items.first.toSummary();
      expect(v.peak, '17–22h');
      expect(v.pricePeak, 120000);
      expect(v.distanceKm, closeTo(1.2, .001));
      final cards = cardsFor(page.items, (lat: 10.7385, lng: 106.719));
      expect(cards.every((c) => c.extra.mapX >= 0 && c.extra.mapX <= 1 && c.extra.freeTonight == -1), isTrue);
    });
  });
}
