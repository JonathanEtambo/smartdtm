import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/config/tenant_config.dart';
import '../core/storage/preferences.dart';
import '../features/home/presentation/screens.dart';
import '../l10n/app_localizations.dart';
import 'theme/app_theme.dart';

class ChbpApp extends ConsumerWidget {
  const ChbpApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    return MaterialApp.router(
      title: TenantConfig.appName,
      debugShowCheckedModeBanner: false,
      locale: settings.locale,
      supportedLocales: const [Locale('fr'), Locale('en'), Locale('ru')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supported) => supported.firstWhere(
        (e) => e.languageCode == locale?.languageCode,
        orElse: () => const Locale('fr'),
      ),
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      routerConfig: _router,
    );
  }
}

final _router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingScreen()),
    GoRoute(path: '/', builder: (c, s) => const MainShell()),
    // Old IPTV bookmarks return to the YouTube catalogue.
    GoRoute(path: '/channel/:slug', redirect: (_, _) => '/'),
    GoRoute(path: '/channels/search', redirect: (_, _) => '/'),
    GoRoute(
      path: '/replay/:id',
      builder: (c, s) => ReplayDetailScreen(id: s.pathParameters['id']!),
    ),
    GoRoute(
      path: '/watch/:id',
      builder: (c, s) => ReplayPlayerScreen(id: s.pathParameters['id']!),
    ),
  ],
);
