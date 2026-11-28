import '../../../../core/config/replay_config.dart';
import '../../../../core/localization/localized_text.dart';
import '../domain/media_models.dart';

LocalizedText tr(String fr, String en, String ru) =>
    LocalizedText({'fr': fr, 'en': en, 'ru': ru});
final categories = <Category>[
  Category(
    id: 'news',
    slug: 'news',
    name: tr('Journal', 'News', 'Новости'),
    description: tr(
      'Information internationale',
      'International information',
      'Международная информация',
    ),
    icon: 'newspaper',
  ),
  Category(
    id: 'tech',
    slug: 'technology',
    name: tr('Technologie', 'Technology', 'Технологии'),
    description: tr(
      'Innovation et numérique',
      'Innovation and digital',
      'Инновации и цифровые технологии',
    ),
    icon: 'memory',
  ),
  Category(
    id: 'education',
    slug: 'education',
    name: tr('Éducation', 'Education', 'Образование'),
    description: tr(
      'Apprendre et comprendre',
      'Learn and understand',
      'Учиться и понимать',
    ),
    icon: 'school',
  ),
  Category(
    id: 'culture',
    slug: 'culture',
    name: tr('Culture', 'Culture', 'Культура'),
    description: tr(
      'Arts et société',
      'Arts and society',
      'Искусство и общество',
    ),
    icon: 'palette',
  ),
  Category(
    id: 'faith',
    slug: 'faith',
    name: tr('Religion', 'Religion', 'Религия'),
    description: tr(
      'Foi et spiritualité',
      'Faith and spirituality',
      'Вера и духовность',
    ),
    icon: 'church',
  ),
  Category(
    id: 'documentary',
    slug: 'documentary',
    name: tr('Documentaire', 'Documentary', 'Документальный фильм'),
    description: tr(
      'Regards sur le monde',
      'Views of the world',
      'Взгляды на мир',
    ),
    icon: 'movie',
  ),
];

final _titles = [
  tr('Journal international', 'International News', 'Международные новости'),
  tr(
    'Innovation et technologie',
    'Innovation and Technology',
    'Инновации и технологии',
  ),
  tr('Culture et société', 'Culture and Society', 'Культура и общество'),
  tr('Programme éducatif', 'Educational Program', 'Образовательная программа'),
  tr('Culte en direct', 'Live Worship Service', 'Богослужение в прямом эфире'),
  tr(
    'Horizons documentaires',
    'Documentary Horizons',
    'Документальные горизонты',
  ),
  tr('Jeunesse créative', 'Creative Youth', 'Творческая молодёжь'),
  tr(
    'Dialogue international',
    'International Dialogue',
    'Международный диалог',
  ),
  tr('Musique sans frontières', 'Music Without Borders', 'Музыка без границ'),
  tr('Science pour tous', 'Science for Everyone', 'Наука для всех'),
  tr('Patrimoine vivant', 'Living Heritage', 'Живое наследие'),
  tr('Regards sur l’avenir', 'Looking to the Future', 'Взгляд в будущее'),
];
final replays = List<Replay>.generate(12, (i) {
  final cat = categories[i % categories.length];
  return Replay(
    id: 'replay-${i + 1}',
    slug: 'program-${i + 1}',
    title: _titles[i],
    shortDescription: tr(
      'Une émission internationale accessible à tous.',
      'An international program accessible to everyone.',
      'Международная программа, доступная каждому.',
    ),
    fullDescription: tr(
      'Découvrez des échanges, des reportages et des perspectives qui rapprochent les cultures.',
      'Discover conversations, reports and perspectives that bring cultures together.',
      'Откройте для себя беседы, репортажи и взгляды, объединяющие культуры.',
    ),
    videoUrl: '${ReplayConfig.baseUrl}/demo-${i + 1}.mp4',
    videoType: VideoType.mp4,
    categoryId: cat.id,
    categoryName: cat.name,
    presenter: 'CHBP Studio',
    broadcastDate: DateTime(2026, 8, 2).subtract(Duration(days: i)),
    publishedAt: DateTime(2026, 8, 2).subtract(Duration(days: i)),
    duration: Duration(minutes: 35 + i * 4),
    seasonNumber: 1,
    episodeNumber: i + 1,
    viewCount: 1200 + i * 731,
    isFeatured: i == 0,
    isPopular: i < 4,
    tags: [cat.name, tr('International', 'International', 'Международный')],
  );
});

final programs = List<Program>.generate(10, (i) {
  final cat = categories[i % categories.length];
  final start = DateTime.now().add(Duration(hours: i - 2));
  return Program(
    id: 'program-${i + 1}',
    title: _titles[i],
    description: tr('Programme CHBP', 'CHBP program', 'Программа CHBP'),
    category: cat.name,
    presenter: 'CHBP Studio',
    start: start,
    end: start.add(const Duration(minutes: 55)),
    replayId: i < 6 ? 'replay-${i + 1}' : null,
  );
});

List<Replay> searchReplays(String query, String language) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return replays;
  return replays
      .where(
        (r) => [
          r.title.resolve(language),
          r.shortDescription.resolve(language),
          r.categoryName.resolve(language),
          r.presenter,
          ...r.tags.map((e) => e.resolve(language)),
        ].any((v) => v.toLowerCase().contains(q)),
      )
      .toList();
}
