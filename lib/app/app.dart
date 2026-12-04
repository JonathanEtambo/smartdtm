import 'dart:async';
import 'dart:convert';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;

import '../core/config/tenant_config.dart';
import '../core/config/environment.dart';
import '../core/storage/preferences.dart';
import '../features/home/presentation/screens.dart';
import '../features/replays/presentation/my_downloads_screen.dart';
import '../features/replays/presentation/download_progress_overlay.dart';
import '../l10n/app_localizations.dart';
import 'theme/app_theme.dart';

class ChbpApp extends ConsumerStatefulWidget {
  const ChbpApp({super.key});
  @override
  ConsumerState<ChbpApp> createState() => _ChbpAppState();
}

class _ChbpAppState extends ConsumerState<ChbpApp> {
  StreamSubscription<Uri>? _links;
  @override
  void initState() {
    super.initState();
    final appLinks = AppLinks();
    unawaited(appLinks.getInitialLink().then((uri) { if (uri != null) unawaited(_openShare(uri)); }));
    _links = appLinks.uriLinkStream.listen((uri) { unawaited(_openShare(uri)); });
  }

  Future<void> _openShare(Uri uri) async {
    final isWeb = uri.scheme == 'https' &&
        (uri.host == 'eglisedtm.org' || uri.host == 'live.fermekilo6.com') &&
        uri.pathSegments.length == 2 && uri.pathSegments.first == 'v';
    final isScheme = uri.scheme == 'smartdtm' && uri.host == 'v' && uri.pathSegments.length == 1;
    if ((!isWeb && !isScheme) || uri.hasQuery || uri.hasFragment) return;
    final code = isWeb ? uri.pathSegments.last : uri.pathSegments.single;
    if (!RegExp(r'^[A-Za-z0-9_-]{48}$').hasMatch(code)) return;
    final base = VodConfig.apiBaseUrl;
    if (!base.startsWith('https://')) return;
    try {
      final response = await http.get(Uri.parse('$base/share/$code')).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final envelope = jsonDecode(response.body) as Map<String, dynamic>;
      final id = (envelope['data'] as Map<String, dynamic>?)?['id'];
      if (mounted && id is int && id > 0) _router.go('/replay/$id');
    } catch (_) { /* Invalid or unavailable share link stays on the current page. */ }
  }

  @override
  void dispose() { _links?.cancel(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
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
      builder: (context, child) => Stack(fit: StackFit.expand, children: [
        child ?? const SizedBox.shrink(),
        const DownloadProgressOverlay(),
      ]),
    );
  }
}

final _router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(path: '/splash', builder: (c, s) => const SplashScreen()),
    GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingScreen()),
    GoRoute(path: '/', builder: (c, s) => const MainShell()),
    GoRoute(path: '/downloads', builder: (c, s) => const MyDownloadsScreen()),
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
