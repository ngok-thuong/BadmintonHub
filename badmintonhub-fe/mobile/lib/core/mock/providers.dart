// Riverpod providers exposing mock data. When the API lands, swap these for repository-backed providers
// without touching the screens (CLAUDE.md: no API calls inside widgets).
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'canon.dart';

final meProvider = Provider<Player>((_) => Canon.me);
final membersProvider = Provider<List<Player>>((_) => Canon.members);
final myClubsProvider = Provider<List<ClubSummary>>((_) => const [Canon.smashers, Canon.phuMyHung, Canon.itSaigon]);
final tonightSessionProvider = Provider<SessionSummary>((_) => Canon.tonight);
final venuesProvider = Provider<List<VenueSummary>>((_) => Canon.venues);
final pendingExpensesProvider = Provider<List<ExpenseSummary>>((_) => Canon.expenses);
