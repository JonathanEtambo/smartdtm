import 'dart:convert';
import 'package:chbp_connect/app/theme/app_theme.dart';
import 'package:chbp_connect/features/client_features/data/client_features_repository.dart';
import 'package:chbp_connect/features/client_features/presentation/client_features_screens.dart';
import 'package:chbp_connect/features/replays/data/member_account.dart';
import 'package:chbp_connect/features/youtube/data/youtube_repository.dart';
import 'package:chbp_connect/features/youtube/presentation/youtube_catalog_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response envelope(Object data, {int status = 200}) => http.Response(
  jsonEncode({'success': true, 'data': data, 'meta': {}, 'error': null}),
  status,
  headers: {'content-type': 'application/json'},
);

class TestMemberAccount extends MemberAccount {
  @override
  String? get token => 'a' * 64;
  @override
  bool get signedIn => true;
}

class FailingYoutubeRepository extends YoutubeRepository {
  FailingYoutubeRepository()
    : super(
        'https://backend.invalid/api/youtube',
        client: MockClient((_) async => throw StateError('offline')),
      );
  int requests = 0;
  @override
  Future<YoutubePage> list(
    String resource, {
    Map<String, String>? query,
  }) async {
    requests++;
    throw StateError('offline');
  }
}

class StaticLiveRepository extends YoutubeRepository {
  StaticLiveRepository() : super('https://backend.invalid/api/youtube');
  @override
  Future<YoutubePage> list(
    String resource, {
    Map<String, String>? query,
  }) async => YoutubePage(
    resource == '/live'
        ? [
            {
              'id': 11,
              'title': 'Culte en cours',
              'broadcast_type': 'live',
              'stale': false,
              'channel_name': 'Église DTM',
            },
          ]
        : [
            {
              'id': 12,
              'title': 'Culte à venir',
              'broadcast_type': 'upcoming',
              'stale': false,
              'channel_name': 'Église DTM',
            },
          ],
    const {},
  );
}

void main() {
  testWidgets('church summary uses the configured server identity', (
    tester,
  ) async {
    Uri? requested;
    var requests = 0;
    final repo = ClientFeaturesRepository(
      'https://smartdtm.example/api/v1',
      client: MockClient((request) async {
        requests++;
        requested = request.url;
        return envelope({
          'id': 7,
          'name': 'Église officielle',
          'description': 'Bienvenue à notre communauté',
          'logo': null,
        });
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: ClientChurchSummary(tenant: 0, refresh: 0)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requested?.path, '/api/v1/church-contact');
    expect(requested?.queryParameters.containsKey('tenant_id'), isFalse);
    expect(find.text('Église officielle'), findsOneWidget);
    expect(find.text('Bienvenue à notre communauté'), findsOneWidget);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: ClientChurchSummary(tenant: 0, refresh: 0)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requests, 1);
  });
  testWidgets('home banner loads the published tenant announcement', (
    tester,
  ) async {
    Uri? requested;
    final repo = ClientFeaturesRepository(
      'https://smartdtm.example/api/v1',
      client: MockClient((request) async {
        requested = request.url;
        return envelope([
          {
            'id': 1,
            'title': 'PRIÈRE DU SOIR',
            'description': 'Programme de prière',
            'category': 'SOIR',
            'image_url': null,
            'action_url': null,
          },
        ]);
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(
          home: Scaffold(body: ClientHomeBanner(tenant: 1, refresh: 0)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(requested?.path, '/api/v1/announcements');
    expect(requested?.queryParameters.containsKey('tenant_id'), isFalse);
    expect(find.text('PRIÈRE DU SOIR'), findsOneWidget);
  });

  testWidgets('announcement with no action exposes its full long description', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final description = List.filled(
      35,
      'La communauté se retrouve pour prier.',
    ).join(' ');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnnouncementCarousel(
            tenant: 1,
            items: [
              {'title': 'Soirée de prière', 'description': description},
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Lire l’annonce  →'));
    await tester.pumpAndSettle();
    final fullText = tester.widget<SelectableText>(find.byType(SelectableText));
    expect(fullText.data, description);
    expect(find.text('Ouvrir le lien'), findsNothing);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets(
    'announcement carousel handles empty, manual and automatic pages',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AnnouncementCarousel(items: [], tenant: 1)),
        ),
      );
      expect(find.byType(PageView), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AnnouncementCarousel(
              tenant: 1,
              items: [
                {
                  'title': 'Annonce A',
                  'description': 'Première',
                  'category': 'Culte',
                },
                {
                  'title': 'Annonce B',
                  'description': 'Deuxième',
                  'category': 'Événement',
                },
              ],
            ),
          ),
        ),
      );
      expect(find.text('Annonce A'), findsOneWidget);
      await tester.tap(find.byTooltip('Suivant'));
      await tester.pumpAndSettle();
      expect(find.text('Annonce B'), findsOneWidget);
      await tester.pump(const Duration(seconds: 18));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Annonce A'), findsOneWidget);
    },
  );

  testWidgets('inactive announcement carousel does not auto advance', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnnouncementCarousel(
            tenant: 1,
            active: false,
            items: const [
              {'title': 'Annonce A'},
              {'title': 'Annonce B'},
            ],
          ),
        ),
      ),
    );
    final controller = tester
        .widget<PageView>(find.byType(PageView))
        .controller!;
    await tester.pump(const Duration(seconds: 18));
    expect(controller.page, 0);
  });

  testWidgets('prayer form validates and sends only submitted message', (
    tester,
  ) async {
    Map<String, dynamic>? submitted;
    final repo = ClientFeaturesRepository(
      'https://backend.invalid/api/v1',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/prayer-requests');
        expect(request.url.queryParameters.containsKey('tenant_id'), isFalse);
        expect(request.headers['Authorization'], 'Bearer ${'a' * 64}');
        submitted = jsonDecode(request.body) as Map<String, dynamic>;
        return envelope({'received': true}, status: 201);
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientFeaturesRepositoryProvider.overrideWithValue(repo),
          memberAccountProvider.overrideWithValue(TestMemberAccount()),
        ],
        child: const MaterialApp(home: PrayerRequestScreen(tenant: 2)),
      ),
    );
    expect(submitted, isNull);
    await tester.scrollUntilVisible(
      find.byKey(const Key('prayer-first-name')),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byKey(const Key('prayer-first-name')), 'Jean');
    await tester.enterText(find.byKey(const Key('prayer-last-name')), 'Dupont');
    await tester.enterText(
      find.byKey(const Key('prayer-phone')),
      '+243 123456789',
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('prayer-message')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const Key('prayer-message')),
      'Merci de prier pour ma famille.',
    );
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('prayer-submit')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('prayer-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('prayer-submit')));
    await tester.pumpAndSettle();
    expect(submitted?['message'], 'Merci de prier pour ma famille.');
    expect(submitted?['first_name'], 'Jean');
    expect(submitted?['last_name'], 'Dupont');
    expect(submitted?['phone'], '+243 123456789');
    expect(submitted?['recontact_requested'], false);
    expect(find.textContaining('Votre demande a été reçue'), findsOneWidget);
  });

  testWidgets('Mobile Money button only shows maintenance', (tester) async {
    var requests = 0;
    final repo = ClientFeaturesRepository(
      'https://backend.invalid/api/v1',
      client: MockClient((_) async {
        requests++;
        return envelope({'payment_enabled': false, 'methods': []});
      }),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: DonationScreen(tenant: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('paiement intégré est en préparation'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Aucune méthode de versement vérifiée'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('donation-mobile-money')));
    await tester.pumpAndSettle();
    expect(find.text('Paiement en maintenance'), findsOneWidget);
    expect(
      find.textContaining('Aucun paiement n’a été initié'),
      findsOneWidget,
    );
    expect(requests, 1);
  });

  for (final (width, mode) in [
    (360.0, ThemeMode.light),
    (1024.0, ThemeMode.dark),
  ]) {
    testWidgets('prayer form fits $width in $mode', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            memberAccountProvider.overrideWithValue(TestMemberAccount()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            home: const PrayerRequestScreen(tenant: 1),
          ),
        ),
      );
      expect(find.text('Confiez-nous votre prière'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('prayer-submit')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('donation page fits $width in $mode', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = ClientFeaturesRepository(
        'https://backend.invalid/api/v1',
        client: MockClient(
          (_) async => envelope({'church_name': 'Église DTM', 'methods': []}),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            home: const DonationScreen(tenant: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('donation-mobile-money')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('contact omits absent coordinates', (tester) async {
    final repo = ClientFeaturesRepository(
      'https://backend.invalid/api/v1',
      client: MockClient(
        (_) async => envelope({
          'name': 'Église A',
          'phone': null,
          'email': null,
          'address': null,
          'website': null,
        }),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
        child: const MaterialApp(home: ChurchContactScreen(tenant: 1)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Église A'), findsOneWidget);
    expect(
      find.textContaining('pas encore publié ses coordonnées'),
      findsOneWidget,
    );
  });

  for (final (width, mode) in [
    (360.0, ThemeMode.light),
    (1024.0, ThemeMode.dark),
  ]) {
    testWidgets('contact details fit width $width in $mode', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = ClientFeaturesRepository(
        'https://backend.invalid/api/v1',
        client: MockClient(
          (_) async => envelope({
            'name': 'Église DTM',
            'address': 'Kinshasa / Limete / Kingabwa',
            'phone': '+243994141658',
            'email': 'eglisedtm@example.com',
            'hours': '7h00 - 18h00',
          }),
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clientFeaturesRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            home: const ChurchContactScreen(tenant: 1),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Église DTM'), findsOneWidget);
      expect(find.text('Kinshasa / Limete / Kingabwa'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final width in [360.0, 1024.0]) {
    testWidgets('live page header fits width $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: YoutubeCatalogScreen(
              section: YoutubeSection.live,
              active: false,
            ),
          ),
        ),
      );
      expect(find.text('Vivez les directs de votre église'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final (width, mode) in [
    (360.0, ThemeMode.light),
    (1024.0, ThemeMode.dark),
  ]) {
    testWidgets('live cards fit width $width in $mode', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            youtubeRepositoryProvider.overrideWithValue(StaticLiveRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: mode,
            home: const YoutubeCatalogScreen(section: YoutubeSection.live),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Culte en cours'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Culte à venir'), 250);
      expect(find.text('Culte à venir'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test(
    'repository resolves uploaded images against its configured origin',
    () async {
      final repo = ClientFeaturesRepository(
        'https://backend.invalid/api/v1',
        client: MockClient(
          (_) async => envelope([
            {'id': 1, 'image_url': '/uploads/announcements/1/a.jpg'},
          ]),
        ),
      );
      expect(
        (await repo.announcements(1)).single['image_url'],
        'https://backend.invalid/uploads/announcements/1/a.jpg',
      );
    },
  );
  testWidgets('carousel remains usable on a small screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Scaffold(
          body: AnnouncementCarousel(
            tenant: 1,
            items: [
              {
                'title': 'Annonce très importante pour la communauté',
                'description':
                    'Texte de présentation de cette annonce de l’église',
                'category': 'Événement',
              },
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Annonce très importante'), findsOneWidget);
  });
  testWidgets('home services remain accessible when YouTube catalogue fails', (
    tester,
  ) async {
    final client = ClientFeaturesRepository(
      'https://backend.invalid/api/v1',
      client: MockClient((_) async => envelope([])),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientFeaturesRepositoryProvider.overrideWithValue(client),
          youtubeRepositoryProvider.overrideWithValue(
            FailingYoutubeRepository(),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('fr'),
          home: Scaffold(
            body: YoutubeCatalogScreen(section: YoutubeSection.home),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byType(ClientHomeActions),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(ClientHomeActions), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(3));
  });

  testWidgets('home refreshes when returning from another page', (
    tester,
  ) async {
    final youtube = FailingYoutubeRepository();
    final navigation = GlobalKey<NavigatorState>();
    final client = ClientFeaturesRepository(
      'https://backend.invalid/api/v1',
      client: MockClient((_) async => envelope([])),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clientFeaturesRepositoryProvider.overrideWithValue(client),
          youtubeRepositoryProvider.overrideWithValue(youtube),
        ],
        child: MaterialApp(
          navigatorKey: navigation,
          home: const Scaffold(
            body: YoutubeCatalogScreen(section: YoutubeSection.home),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = youtube.requests;
    navigation.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Autre page')),
      ),
    );
    await tester.pumpAndSettle();
    navigation.currentState!.pop();
    await tester.pumpAndSettle();
    expect(youtube.requests, greaterThan(before));
  });
}
