import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'core/push/push_providers.dart';
import 'core/router/app_router.dart';
import 'core/ui/platform.dart';
import 'core/ui/theme.dart';
import 'core/ui/tokens.dart';
import 'l10n/l10n.dart';

void main() {
  // Fonts ship in assets/google_fonts → no network fetch, no Roboto flash on first paint.
  GoogleFonts.config.allowRuntimeFetching = false;
  runApp(const ProviderScope(child: SmashClubApp()));
}

class SmashClubApp extends ConsumerWidget {
  const SmashClubApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    ref.watch(pushControllerProvider); // device token registration + push taps (no-op without FCM)
    final platform = platformOverrideFromUrl() ?? Theme.of(context).platform;
    return MaterialApp.router(
      title: 'SmashClub',
      debugShowCheckedModeBanner: false,
      theme: buildRallyTheme(platform: platform),
      locale: const Locale('vi'),
      supportedLocales: AppLocalizations.supportedLocales,
      // material_ui / cupertino_ui ship their own Global*Localizations, so list them explicitly instead of
      // AppLocalizations.localizationsDelegates (which points at flutter_localizations' Material/Cupertino ones).
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      // On wide screens (desktop browser preview) keep the 430px phone column centred.
      builder: (context, child) {
        final w = MediaQuery.sizeOf(context).width;
        if (w <= 600) return child!;
        return ColoredBox(
          color: const Color(0xFFDDE1EC),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSpace.maxAppWidth),
              child: MediaQuery(data: MediaQuery.of(context).copyWith(size: Size(AppSpace.maxAppWidth, MediaQuery.sizeOf(context).height)), child: child!),
            ),
          ),
        );
      },
    );
  }
}
