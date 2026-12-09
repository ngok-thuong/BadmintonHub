# Route ↔ màn ↔ prototype (49)

| Route | Màn (class) | File | Prototype |
|---|---|---|---|
| `/splash` | `SplashScreen` | `lib/features/onboarding/presentation/splash_screen.dart` | `prototype/pages/onboarding/splash.html` |
| `/login` | `LoginScreen` | `lib/features/auth/presentation/login_screen.dart` | `prototype/pages/auth/login.html` |
| `/register` | `LoginScreen(register: true)` | `lib/features/auth/presentation/login_screen.dart` | — *(dùng chung layout `login.html`)* |
| `/register/password` | `SetPasswordScreen` | `lib/features/auth/presentation/set_password_screen.dart` | — *(đặt mật khẩu sau mã email)* |
| `/forgot-password` | `ForgotPasswordScreen` | `lib/features/auth/presentation/forgot_password_screen.dart` | — *(mã email + mật khẩu mới)* |
| `/login/otp` | `OtpScreen` | `lib/features/auth/presentation/otp_screen.dart` | `prototype/pages/auth/otp.html` |
| `/unlock` | `UnlockScreen` | `lib/features/auth/biometric/unlock_screen.dart` | — *(màn khoá sinh trắc học, F01 UC-01-09)* |
| `/onboarding/profile` | `ProfileSetupScreen` | `lib/features/onboarding/presentation/profile_setup_screen.dart` | `prototype/pages/onboarding/profile-setup.html` |
| `/onboarding/club` | `JoinClubOnboardingScreen` | `lib/features/onboarding/presentation/join_club_onboarding_screen.dart` | `prototype/pages/onboarding/join-club.html` |
| `/home` | `HomeScreen` | `lib/features/home/presentation/home_screen.dart` | `prototype/pages/home/home.html` |
| `/notifications` | `NotificationsScreen` | `lib/features/system/presentation/notifications_screen.dart` | `prototype/pages/system/notifications.html` |
| `/sessions` | `CalendarScreen` | `lib/features/sessions/presentation/calendar_screen.dart` | `prototype/pages/sessions/calendar.html` |
| `/sessions/:id` | `SessionDetailScreen` | `lib/features/sessions/presentation/session_detail_screen.dart` | `prototype/pages/sessions/session-detail.html` |
| `/new/session` | `SessionCreateScreen` | `lib/features/sessions/presentation/session_create_screen.dart` | `prototype/pages/sessions/session-create.html` |
| `/sessions/:id/invite` | `SessionInviteScreen` | `lib/features/sessions/presentation/session_invite_screen.dart` | `prototype/pages/sessions/session-invite.html` |
| `/s/:code` | `SessionJoinScreen` | `lib/features/sessions/presentation/session_join_screen.dart` | `prototype/pages/sessions/session-join.html` |
| `/sessions/:id/matches/new` | `MatchSetupScreen` | `lib/features/matches/presentation/match_setup_screen.dart` | `prototype/pages/matches/match-setup.html` |
| `/matches/:id/live` | `MatchLiveScreen` | `lib/features/matches/presentation/match_live_screen.dart` | `prototype/pages/matches/match-live.html` |
| `/explore` | `ExploreScreen` | `lib/features/explore/presentation/explore_screen.dart` | `prototype/pages/explore/explore.html` |
| `/venues/:id` | `VenueDetailScreen` | `lib/features/explore/presentation/venue_detail_screen.dart` | `prototype/pages/explore/venue-detail.html` |
| `/venues/:id/reviews` | `VenueReviewsScreen` | `lib/features/booking/presentation/venue_reviews_screen.dart` | — (F07) |
| `/bookings/:id` | `BookingHoldScreen` | `lib/features/booking/presentation/booking_hold_screen.dart` | — (F07) |
| `/bookings/:id/session` | `BookingSessionScreen` | `lib/features/booking/presentation/booking_session_screen.dart` | — (F07) |
| `/me/bookings` | `MyBookingsScreen` | `lib/features/booking/presentation/my_bookings_screen.dart` | — (F07) |
| `/me/saved-venues` | `SavedVenuesScreen` | `lib/features/booking/presentation/saved_venues_screen.dart` | — (F07) |
| `/clubs/:id/court-holds` | `CourtHoldsScreen` | `lib/features/booking/presentation/court_holds_screen.dart` | — (F07) |
| `/clubs/:id/court-holds/new` | `CourtHoldCreateScreen` | `lib/features/booking/presentation/court_holds_screen.dart` | — (F07) |
| `/clubs` | `ClubsScreen` | `lib/features/club/presentation/clubs_screen.dart` | `prototype/pages/club/clubs.html` |
| `/clubs/:id` | `ClubOverviewScreen` | `lib/features/club/presentation/club_overview_screen.dart` | `prototype/pages/club/club.html` |
| `/clubs/:id/feed` | `FeedScreen` | `lib/features/club/presentation/feed_screen.dart` | `prototype/pages/club/feed.html` |
| `/clubs/:id/leaderboard` | `LeaderboardScreen` | `lib/features/club/presentation/leaderboard_screen.dart` | `prototype/pages/club/leaderboard.html` |
| `/clubs/:id/members` | `MembersScreen` | `lib/features/club/presentation/members_screen.dart` | `prototype/pages/club/members.html` |
| `/clubs/:id/fund` | `WalletScreen` | `lib/features/wallet/presentation/wallet_screen.dart` | `prototype/pages/wallet/wallet.html` |
| `/new/club` | `ClubCreateScreen` | `lib/features/club/presentation/club_create_screen.dart` | `prototype/pages/club/club-create.html` |
| `/discover/clubs` | `ClubDiscoverScreen` | `lib/features/club/presentation/club_discover_screen.dart` | `prototype/pages/club/club-discover.html` |
| `/discover/clubs/:id` | `ClubJoinScreen.byId` | `lib/features/club/presentation/club_join_screen.dart` | `prototype/pages/club/club-join.html` (vào từ Tìm CLB / gợi ý, không cần mã) |
| `/c/:code` | `ClubJoinScreen` | `lib/features/club/presentation/club_join_screen.dart` | `prototype/pages/club/club-join.html` |
| `/clubs/:id/invite` | `ClubInviteScreen` | `lib/features/club/presentation/club_invite_screen.dart` | `prototype/pages/club/club-invite.html` |
| `/clubs/:id/posts/new` | `PostCreateScreen` | `lib/features/club/presentation/post_create_screen.dart` | `prototype/pages/club/post-create.html` |
| `/posts/:id` | `PostDetailScreen` | `lib/features/club/presentation/post_detail_screen.dart` | `prototype/pages/club/post-detail.html` |
| `/clubs/:id/reports` | `FeedReportsScreen` | `lib/features/club/presentation/feed_reports_screen.dart` | — (F09 UC-09-07: hàng chờ báo cáo, `feed.moderate`) |
| `/clubs/:id/fund/topup` | `TopupScreen` | `lib/features/wallet/presentation/topup_screen.dart` | `prototype/pages/wallet/topup.html` |
| `/clubs/:id/fund/expenses/new` | `ExpenseCreateScreen` | `lib/features/wallet/presentation/expense_create_screen.dart` | `prototype/pages/wallet/expense-create.html` |
| `/clubs/:id/fund/approvals` | `ApprovalsScreen` | `lib/features/wallet/presentation/approvals_screen.dart` | `prototype/pages/wallet/approvals.html` |
| `/clubs/:id/members/:mid/grace` | `DebtGraceScreen` | `lib/features/wallet/presentation/debt_grace_screen.dart` | `prototype/pages/wallet/debt-grace.html` |
| `/clubs/:id/members/:mid/access` | `MemberAccessScreen` | `lib/features/admin/presentation/member_access_screen.dart` | `prototype/pages/admin/member-access.html` |
| `/clubs/:id/audit` | `SecurityLogScreen` | `lib/features/admin/presentation/security_log_screen.dart` | `prototype/pages/admin/security-log.html` |
| `/clubs/:id/audit/:aid` | `AuditDetailScreen` | `lib/features/admin/presentation/audit_detail_screen.dart` | `prototype/pages/admin/audit-detail.html` |
| `/me` | `ProfileScreen` | `lib/features/profile/presentation/profile_screen.dart` | `prototype/pages/profile/profile.html` |
| `/me/settings` | `SettingsScreen` | `lib/features/profile/presentation/settings_screen.dart` | `prototype/pages/profile/settings.html` |
| `/me/settings/sign-in-methods` | `SignInMethodsScreen` | `lib/features/auth/presentation/sign_in_methods_screen.dart` | — *(chưa có trong prototype, F01 §11 câu 5)* |
| `/me/edit` | `ProfileEditScreen` | `lib/features/profile/presentation/profile_edit_screen.dart` | `prototype/pages/profile/profile-edit.html` |
| `/players/:id` | `PlayerScreen` | `lib/features/profile/presentation/player_screen.dart` | `prototype/pages/profile/player.html` |
| `/search` | `SearchScreen` | `lib/features/system/presentation/search_screen.dart` | `prototype/pages/system/search.html` |
| `/offline` | `OfflineScreen` | `lib/features/system/presentation/offline_screen.dart` | `prototype/pages/system/offline.html` |
| `/states` | `StatesScreen` | `lib/features/system/presentation/states_screen.dart` | `prototype/pages/system/states.html` |
| `/scan` | `ScanScreen` | `lib/features/invite/presentation/scan_screen.dart` | `prototype/pages/invite/scan.html` |
| `/clubs/:id/upgrade` | `PaywallScreen` | `lib/features/billing/presentation/paywall_screen.dart` | `prototype/pages/billing/paywall.html` |
