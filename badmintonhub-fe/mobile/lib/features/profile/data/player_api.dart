// Repository over the authed Dio for my profile, statistics and other players (F02 UC-02-01/03/04).
// Every call throws [ApiException] (code + Vietnamese message).
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_api.dart' show toApiException;
import '../../auth/data/auth_providers.dart' show dioProvider;
import 'player_models.dart';

class PlayerRepository {
  PlayerRepository(this._dio);
  final Dio _dio;

  Future<T> _get<T>(String path, T Function(Map<String, dynamic> j) parse, [Map<String, dynamic>? query]) async {
    try {
      final r = await _dio.get<dynamic>(path, queryParameters: query);
      return parse(r.data is Map ? Map<String, dynamic>.from(r.data as Map) : <String, dynamic>{});
    } catch (e) {
      throw toApiException(e);
    }
  }

  static List<Map<String, dynamic>> _items(Map<String, dynamic> j) => [for (final e in j['items'] as List? ?? const []) Map<String, dynamic>.from(e as Map)];

  Future<MyProfile> me() => _get('/me', MyProfile.fromJson);

  /// [period]: month | season | year.
  Future<PlayerStats> myStats({String period = 'month'}) => _get('/me/stats', PlayerStats.fromJson, {'period': period});

  /// Newest first. [playerId] null = me (403 ELO_HIDDEN for a player who hides the Elo).
  Future<List<EloEvent>> ratingEvents({String? playerId, required DateTime since, int limit = 100}) => _get(
    playerId == null ? '/me/rating-events' : '/players/$playerId/rating-events',
    (j) => [for (final e in _items(j)) EloEvent.fromJson(e)],
    {'since': since.toUtc().toIso8601String(), 'limit': limit},
  );

  /// Confirmed matches, newest first. [playerId] null = me.
  Future<List<MatchHistory>> matches({String? playerId, int limit = 20}) =>
      _get(playerId == null ? '/me/matches' : '/players/$playerId/matches', (j) => [for (final e in _items(j)) MatchHistory.fromJson(e)], {'limit': limit});

  Future<PlayerProfile> player(String id) => _get('/players/$id', PlayerProfile.fromJson);

  Future<HeadToHead> headToHead(String id) => _get('/players/$id/head-to-head', HeadToHead.fromJson);
}

final playerRepositoryProvider = Provider<PlayerRepository>((ref) => PlayerRepository(ref.watch(dioProvider)));
