// Home dashboard data. Signed in → the user's own primary club and its fund (GET /me/clubs, GET /clubs/{id}/fund);
// signed out → the CANON preview (Smashers Q7), like the other feature providers.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/mock/canon.dart';
import '../../club/data/club_providers.dart';
import '../../wallet/data/fund_providers.dart';

class HomeFund {
  const HomeFund({required this.clubId, required this.clubName, required this.balance, required this.available, required this.held});
  final String clubId, clubName;
  final int balance, available, held;
}

/// The club the home shortcuts (fund pill, "Nạp quỹ") point at: the primary club, else the first one; null = no club.
final homeClubProvider = FutureProvider<({String id, String name})?>((ref) async {
  if (!await clubLive(ref)) return (id: Canon.smashers.id, name: Canon.smashers.name);
  final data = await ref.watch(myClubListProvider.future);
  if (data.clubs.isEmpty) return null;
  final c = data.clubs.firstWhere((c) => c.isPrimary, orElse: () => data.clubs.first);
  return (id: c.id, name: c.name);
}, retry: noRetry);

/// Fund pill on home; null when the user has no club or the club has no fund they can see.
final homeFundProvider = FutureProvider<HomeFund?>((ref) async {
  final club = await ref.watch(homeClubProvider.future);
  if (club == null) return null;
  // "Quỹ CLB {club}" already carries the "CLB" prefix.
  final name = club.name.replaceFirst(RegExp(r'^CLB\s+', caseSensitive: false), '');
  if (!await clubLive(ref)) {
    return HomeFund(clubId: club.id, clubName: name, balance: Canon.fundTotal, available: Canon.fundAvailable, held: Canon.fundHeld);
  }
  final f = await ref.watch(fundOverviewProvider(club.id).future);
  return HomeFund(clubId: club.id, clubName: name, balance: f.balance, available: f.available, held: f.held);
}, retry: noRetry);
