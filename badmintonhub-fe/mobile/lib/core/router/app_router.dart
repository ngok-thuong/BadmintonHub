// Skeleton of all 49 routes (docs/design/IA.md). Screens: lib/features/<feature>/presentation/.
// Tabs: Trang chủ · Lịch đấu · Khám phá · CLB · Cá nhân (StatefulShellRoute keeps each tab's stack).
// Pushed full-screen routes (forms, immersive, details without bottom nav) use the root navigator.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../ui/app_shell.dart';
import '../../features/booking/presentation/booking_hold_screen.dart';
import '../../features/booking/presentation/booking_session_screen.dart';
import '../../features/booking/presentation/court_holds_screen.dart';
import '../../features/booking/presentation/my_bookings_screen.dart';
import '../../features/booking/presentation/saved_venues_screen.dart';
import '../../features/booking/presentation/venue_reviews_screen.dart';
import '../../features/admin/presentation/audit_detail_screen.dart';
import '../../features/admin/presentation/member_access_screen.dart';
import '../../features/admin/presentation/security_log_screen.dart';
import '../../features/auth/data/auth_providers.dart';
import '../../features/auth/data/login_methods.dart';
import '../../features/auth/presentation/forgot_password_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/otp_screen.dart';
import '../../features/auth/presentation/set_password_screen.dart';
import '../../features/auth/biometric/unlock_screen.dart';
import '../../features/auth/presentation/sign_in_methods_screen.dart';
import '../../features/billing/presentation/paywall_screen.dart';
import '../../features/club/presentation/club_create_screen.dart';
import '../../features/club/presentation/club_discover_screen.dart';
import '../../features/club/presentation/club_invite_screen.dart';
import '../../features/club/presentation/club_join_screen.dart';
import '../../features/club/presentation/club_overview_screen.dart';
import '../../features/club/presentation/clubs_screen.dart';
import '../../features/club/presentation/feed_reports_screen.dart';
import '../../features/club/presentation/feed_screen.dart';
import '../../features/club/presentation/leaderboard_screen.dart';
import '../../features/club/presentation/members_screen.dart';
import '../../features/club/presentation/post_create_screen.dart';
import '../../features/club/presentation/post_detail_screen.dart';
import '../../features/explore/presentation/explore_screen.dart';
import '../../features/explore/presentation/venue_detail_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/invite/presentation/scan_screen.dart';
import '../../features/matches/presentation/match_live_screen.dart';
import '../../features/matches/presentation/match_setup_screen.dart';
import '../../features/onboarding/presentation/join_club_onboarding_screen.dart';
import '../../features/onboarding/presentation/profile_setup_screen.dart';
import '../../features/onboarding/presentation/splash_screen.dart';
import '../../features/profile/presentation/player_screen.dart';
import '../../features/profile/presentation/profile_edit_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/settings_screen.dart';
import '../../features/sessions/presentation/calendar_screen.dart';
import '../../features/sessions/presentation/session_create_screen.dart';
import '../../features/sessions/presentation/session_detail_screen.dart';
import '../../features/sessions/presentation/session_invite_screen.dart';
import '../../features/sessions/presentation/session_join_screen.dart';
import '../../features/notifications/data/notification_providers.dart' show liveUserIdProvider;
import '../../features/notifications/presentation/notification_center_screen.dart';
import '../../features/system/presentation/notifications_screen.dart';
import '../../features/system/presentation/offline_screen.dart';
import '../../features/system/presentation/search_screen.dart';
import '../../features/system/presentation/states_screen.dart';
import '../../features/wallet/presentation/approvals_screen.dart';
import '../../features/wallet/presentation/debt_grace_screen.dart';
import '../../features/wallet/presentation/expense_create_screen.dart';
import '../../features/wallet/presentation/topup_screen.dart';
import '../../features/wallet/presentation/wallet_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Build with `--dart-define=REQUIRE_AUTH=true` to bounce signed-out users to /login. Default off: most
/// screens are still mock-backed and are previewed by URL without an account.
const _requireAuth = bool.fromEnvironment('REQUIRE_AUTH');

const _publicPrefixes = ['/splash', '/login', '/register', '/forgot-password', '/s/', '/c/'];

/// Sign-up step 2 (set the password): needs the session the email code just created.
const setPasswordRoute = '/register/password';

/// Reachable while signed in but before onboarding step 2 is saved (BR-01-15, BR-01-21: invite links
/// stay reachable so the deep link can resume after step 2).
const _onboardingAllowed = ['/onboarding/', '/s/', '/c/', '/scan', '/new/club', '/discover/clubs', setPasswordRoute];

/// Pure redirect rule (unit-tested). [needsPassword]: fresh email sign-up without a password yet
/// (see [AuthState.needsPassword]) → held on /register/password.
String? authRedirect(AuthStatus status, String path, {bool requireAuth = _requireAuth, bool needsOnboarding = false, bool needsPassword = false}) {
  if (status == AuthStatus.unknown) return null; // session restore in flight
  // Biometric lock (UC-01-09): only the lock screen and the other sign-in methods are reachable.
  if (status == AuthStatus.locked) {
    return path == '/unlock' || path == '/login' || path.startsWith('/login/') || path == '/forgot-password' ? null : '/unlock';
  }
  final isPublic = _publicPrefixes.any(path.startsWith);
  if (status == AuthStatus.signedIn) {
    final onAuthPage =
        path == '/login' || path.startsWith('/login/') || path == '/register' || path == '/forgot-password' || path == '/splash' || path == '/unlock';
    if (path == '/login/otp') return null; // the OTP screen plays its success overlay, then navigates
    if (needsPassword) return path == setPasswordRoute ? null : setPasswordRoute;
    if (needsOnboarding) return _onboardingAllowed.any(path.startsWith) ? null : '/onboarding/profile';
    return onAuthPage && path != '/splash' ? '/home' : null;
  }
  if (path == '/unlock') return '/login';
  if (path == setPasswordRoute) return '/register'; // no session (deep link / reload): start the sign-up again
  return (requireAuth && !isPublic) ? '/login' : null;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  // Re-run `redirect` whenever the auth state changes (restore finished, login, logout, refresh failure).
  final authChanges = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => authChanges.value++);
  ref.onDispose(authChanges.dispose);
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: authChanges,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final password = ref.read(loginMethodsProvider).password;
      return authRedirect(auth.status, state.uri.path, needsOnboarding: auth.needsOnboarding, needsPassword: password && auth.needsPassword);
    },
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (c, s, shell) => AppShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
              // Signed in → the API-backed centre; signed out → the CANON preview.
              GoRoute(
                path: '/notifications',
                builder: (c, s) =>
                    Consumer(builder: (c, ref, _) => ref.watch(liveUserIdProvider) != null ? const NotificationCenterScreen() : const NotificationsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/sessions', builder: (c, s) => const CalendarScreen()),
              GoRoute(
                path: '/sessions/:id',
                builder: (c, s) => SessionDetailScreen(id: s.pathParameters['id']!),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/explore', builder: (c, s) => const ExploreScreen())],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/clubs', builder: (c, s) => const ClubsScreen()),
              GoRoute(
                path: '/clubs/:id',
                builder: (c, s) => ClubOverviewScreen(id: s.pathParameters['id']!),
              ),
              GoRoute(
                path: '/clubs/:id/feed',
                builder: (c, s) => FeedScreen(id: s.pathParameters['id']!),
              ),
              GoRoute(
                path: '/clubs/:id/leaderboard',
                builder: (c, s) => LeaderboardScreen(id: s.pathParameters['id']!),
              ),
              GoRoute(
                path: '/clubs/:id/members',
                builder: (c, s) => MembersScreen(id: s.pathParameters['id']!),
              ),
              GoRoute(
                path: '/clubs/:id/fund',
                builder: (c, s) => WalletScreen(id: s.pathParameters['id']!),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: '/me', builder: (c, s) => const ProfileScreen())],
          ),
        ],
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/splash', builder: (c, s) => const SplashScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/login', builder: (c, s) => const LoginScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/register', builder: (c, s) => const LoginScreen(register: true)),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: setPasswordRoute, builder: (c, s) => const SetPasswordScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/forgot-password',
        builder: (c, s) => ForgotPasswordScreen(initialEmail: s.extra is String ? s.extra as String : null),
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/login/otp', builder: (c, s) => const OtpScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/unlock', builder: (c, s) => const UnlockScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/onboarding/profile', builder: (c, s) => const ProfileSetupScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/onboarding/club', builder: (c, s) => const JoinClubOnboardingScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/new/session', builder: (c, s) => const SessionCreateScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/sessions/:id/invite',
        builder: (c, s) => SessionInviteScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/s/:code',
        builder: (c, s) => SessionJoinScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/sessions/:id/matches/new',
        builder: (c, s) => MatchSetupScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/matches/:id/live',
        builder: (c, s) => MatchLiveScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/venues/:id',
        builder: (c, s) => VenueDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/venues/:id/reviews',
        builder: (c, s) => VenueReviewsScreen(venueId: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/bookings/:id',
        builder: (c, s) => BookingHoldScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/bookings/:id/session',
        builder: (c, s) => BookingSessionScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/me/bookings', builder: (c, s) => const MyBookingsScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/me/saved-venues', builder: (c, s) => const SavedVenuesScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/court-holds',
        builder: (c, s) => CourtHoldsScreen(clubId: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/court-holds/new',
        builder: (c, s) => CourtHoldCreateScreen(clubId: s.pathParameters['id']!),
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/new/club', builder: (c, s) => const ClubCreateScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/discover/clubs', builder: (c, s) => const ClubDiscoverScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/discover/clubs/:id',
        builder: (c, s) => ClubJoinScreen.byId(clubId: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/c/:code',
        builder: (c, s) => ClubJoinScreen(code: s.pathParameters['code']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/invite',
        builder: (c, s) => ClubInviteScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/posts/new',
        builder: (c, s) => PostCreateScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/reports',
        builder: (c, s) => FeedReportsScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/posts/:id',
        builder: (c, s) => PostDetailScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/fund/topup',
        builder: (c, s) => TopupScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/fund/expenses/new',
        builder: (c, s) => ExpenseCreateScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/fund/approvals',
        builder: (c, s) => ApprovalsScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/members/:mid/grace',
        builder: (c, s) => DebtGraceScreen(id: s.pathParameters['id']!, mid: s.pathParameters['mid']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/members/:mid/access',
        builder: (c, s) => MemberAccessScreen(id: s.pathParameters['id']!, mid: s.pathParameters['mid']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/audit',
        builder: (c, s) => SecurityLogScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/audit/:aid',
        builder: (c, s) => AuditDetailScreen(id: s.pathParameters['id']!, aid: s.pathParameters['aid']!),
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/me/settings', builder: (c, s) => const SettingsScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/me/settings/sign-in-methods', builder: (c, s) => const SignInMethodsScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/me/edit', builder: (c, s) => const ProfileEditScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/players/:id',
        builder: (c, s) => PlayerScreen(id: s.pathParameters['id']!),
      ),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/search', builder: (c, s) => const SearchScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/offline', builder: (c, s) => const OfflineScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/states', builder: (c, s) => const StatesScreen()),
      GoRoute(parentNavigatorKey: rootNavigatorKey, path: '/scan', builder: (c, s) => const ScanScreen()),
      GoRoute(
        parentNavigatorKey: rootNavigatorKey,
        path: '/clubs/:id/upgrade',
        builder: (c, s) => PaywallScreen(id: s.pathParameters['id']!),
      ),
    ],
  );
});
