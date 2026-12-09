// Local draft of "Tạo bài viết" per club (UC-09-02 A1: the server keeps no drafts in P1).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FeedDraftStore {
  const FeedDraftStore();
  String _k(String clubId) => 'feed_draft_$clubId';

  Future<String?> read(String clubId) async {
    try {
      return (await SharedPreferences.getInstance()).getString(_k(clubId));
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String clubId, String body) async {
    try {
      final p = await SharedPreferences.getInstance();
      body.trim().isEmpty ? await p.remove(_k(clubId)) : await p.setString(_k(clubId), body);
    } catch (_) {}
  }

  Future<void> clear(String clubId) => write(clubId, '');
}

final feedDraftStoreProvider = Provider<FeedDraftStore>((_) => const FeedDraftStore());
