// Invite codes recognised by the QR scanner / manual code entry (prototype pages/invite/scan.html, CANON).
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum InviteKind { session, club }

class InviteTarget {
  const InviteTarget({required this.code, required this.kind, required this.name, required this.sub});
  final String code, name, sub;
  final InviteKind kind;

  /// go_router path: `/s/<code>` (session join) or `/c/<code>` (club join).
  String get path => kind == InviteKind.session ? '/s/$code' : '/c/$code';
}

abstract final class InviteMock {
  /// 32-char invite alphabet — no O, I, 0, 1.
  static const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static const targets = <String, InviteTarget>{
    '8QXK2M': InviteTarget(code: '8QXK2M', kind: InviteKind.session, name: 'Giao lưu thường kỳ Thứ 5', sub: 'Tối nay 19:30 · Sân Tân Phong · còn 1/8 slot'),
    'R4TW7N': InviteTarget(code: 'R4TW7N', kind: InviteKind.session, name: 'Giao lưu thường kỳ Thứ 7', sub: 'Thứ 7 22/11 07:00 · Sân Tân Phong · còn 5/8 slot'),
    'Q7SMSH': InviteTarget(code: 'Q7SMSH', kind: InviteKind.club, name: 'CLB Smashers Q7', sub: '24 thành viên · chế độ Duyệt'),
    'PMH6AM': InviteTarget(code: 'PMH6AM', kind: InviteKind.club, name: 'Cầu Lông Sáng Phú Mỹ Hưng', sub: '12 thành viên · chế độ Duyệt'),
    'TDCLUB': InviteTarget(code: 'TDCLUB', kind: InviteKind.club, name: 'Badminton Thủ Đức Club', sub: '42 thành viên · chế độ Mở'),
  };

  static const sessionLink = 'https://smashclub.app/s/8QXK2M';
  static const clubLink = 'https://smashclub.app/c/Q7SMSH';

  /// Parses a scanned QR payload (smashclub.app/s|c/<code>) or a bare known code.
  static InviteTarget? parse(String text) {
    final t = text.trim();
    final m = RegExp(r'^(?:https?://)?(?:www\.)?smashclub\.app/(s|c)/([A-Za-z0-9]{6})(?:[/?#].*)?$', caseSensitive: false).firstMatch(t);
    if (m != null) {
      final code = m.group(2)!.toUpperCase();
      final kind = m.group(1)!.toLowerCase() == 's' ? InviteKind.session : InviteKind.club;
      return targets[code] ?? InviteTarget(code: code, kind: kind, name: kind == InviteKind.session ? 'Buổi giao lưu' : 'Câu lạc bộ', sub: 'Mã $code');
    }
    return targets[t.toUpperCase()];
  }
}

final inviteLookupProvider = Provider<InviteTarget? Function(String)>((_) => InviteMock.parse);
