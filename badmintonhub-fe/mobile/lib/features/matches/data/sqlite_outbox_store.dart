// Durable outbox of the live scorer on SQLite (F06 §5.2 step 3, §9 "Mất mạng giữa trận"): one row per queued
// score event, keyed by (match_id, seq). Queues left in shared_preferences by older builds are moved here the first
// time the database opens. Web and desktop keep [PrefsOutboxStore] (sqflite has no plugin there), and so does a
// device where the database cannot be opened.
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'live_scorer.dart';

class SqliteOutboxStore implements OutboxStore {
  /// [factory] / [path] are injected by tests (`sqflite_common_ffi`, in-memory database).
  SqliteOutboxStore({this.factory, this.path, OutboxStore? fallback}) : _fallback = fallback ?? PrefsOutboxStore();

  final DatabaseFactory? factory;
  final String? path;
  final OutboxStore _fallback;
  Future<Database?>? _db;

  static const table = 'match_outbox';
  static const fileName = 'match_outbox.db';

  Future<Database?> _open() => _db ??= _init();

  Future<Database?> _init() async {
    try {
      final f = factory ?? databaseFactory;
      final db = await f.openDatabase(
        path ?? '${await f.getDatabasesPath()}/$fileName',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) =>
              db.execute('CREATE TABLE $table (match_id TEXT NOT NULL, seq INTEGER NOT NULL, payload TEXT NOT NULL, PRIMARY KEY (match_id, seq))'),
        ),
      );
      await _migrateFromPrefs(db);
      return db;
    } catch (e) {
      debugPrint('match outbox: SQLite unavailable ($e), using shared_preferences');
      return null;
    }
  }

  /// Moves every `match_outbox_{id}` queue of [PrefsOutboxStore] into the table (a match that already has rows here
  /// keeps them), then removes the old keys.
  Future<void> _migrateFromPrefs(Database db) async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } catch (_) {
      return;
    }
    final keys = prefs.getKeys().where((k) => k.startsWith(PrefsOutboxStore.keyPrefix)).toList();
    for (final key in keys) {
      final matchId = key.substring(PrefsOutboxStore.keyPrefix.length);
      final events = await PrefsOutboxStore().load(matchId);
      await db.transaction((tx) async {
        final has = Sqflite.firstIntValue(await tx.rawQuery('SELECT COUNT(*) FROM $table WHERE match_id = ?', [matchId])) ?? 0;
        if (has == 0) await _insert(tx, matchId, [for (final e in events) (e.seq, jsonEncode(e.toJson()))]);
      });
      await prefs.remove(key);
    }
  }

  static Future<void> _insert(DatabaseExecutor tx, String matchId, List<(int, String)> rows) async {
    final batch = tx.batch();
    for (final (seq, payload) in rows) {
      batch.insert(table, {'match_id': matchId, 'seq': seq, 'payload': payload}, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<List<PendingEvent>> load(String matchId) async {
    final db = await _open();
    if (db == null) return _fallback.load(matchId);
    final rows = await db.query(table, columns: ['payload'], where: 'match_id = ?', whereArgs: [matchId], orderBy: 'seq');
    final out = <PendingEvent>[];
    for (final r in rows) {
      try {
        out.add(PendingEvent.fromJson(Map<String, dynamic>.from(jsonDecode(r['payload'] as String) as Map)));
      } catch (_) {
        // a corrupt row is dropped; hydrate() cuts the queue at the first hole anyway
      }
    }
    return out;
  }

  @override
  Future<void> save(String matchId, List<PendingEvent> events) async {
    // Encode now: the scorer keeps mutating its list while this write waits for the database.
    final snapshot = [...events];
    final rows = [for (final e in snapshot) (e.seq, jsonEncode(e.toJson()))];
    final db = await _open();
    if (db == null) return _fallback.save(matchId, snapshot);
    await db.transaction((tx) async {
      await tx.delete(table, where: 'match_id = ?', whereArgs: [matchId]);
      if (rows.isNotEmpty) await _insert(tx, matchId, rows);
    });
  }

  Future<void> close() async {
    final db = await _db;
    _db = null;
    await db?.close();
  }
}

/// SQLite where sqflite has a plugin (Android, iOS, macOS); shared_preferences elsewhere.
OutboxStore defaultOutboxStore() {
  if (kIsWeb) return PrefsOutboxStore();
  return switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS || TargetPlatform.macOS => SqliteOutboxStore(),
    _ => PrefsOutboxStore(),
  };
}
