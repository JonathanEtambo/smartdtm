import 'package:flutter/material.dart';
import '../../../core/widgets/chbp_logo.dart';

class SmartDtmWelcomePanel extends StatelessWidget {
  const SmartDtmWelcomePanel({
    super.key,
    required this.onVideos,
    required this.onLive,
  });
  final VoidCallback onVideos;
  final VoidCallback onLive;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 720;
      final words = switch (Localizations.localeOf(context).languageCode) {
        'en' => (
          'YOUR CHURCH, EVERYWHERE',
          'A place to watch, listen and stay connected.',
          'Live services, original videos and the life of your church in one place.',
          'Explore videos',
          'Watch live',
        ),
        'ru' => (
          'ВАША ЦЕРКОВЬ РЯДОМ',
          'Смотрите, слушайте, оставайтесь вместе.',
          'Прямые эфиры, видео и жизнь вашей церкви в одном месте.',
          'Смотреть видео',
          'Прямой эфир',
        ),
        _ => (
          'VOTRE ÉGLISE, PARTOUT',
          'Un lieu pour voir, écouter et rester proches.',
          'Directs, vidéos originales et vie de votre église dans un seul espace.',
          'Explorer les vidéos',
          'Voir les directs',
        ),
      };
      final logo = Container(
        width: compact ? 70 : 124,
        height: compact ? 70 : 124,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(compact ? 20 : 32),
          border: Border.all(color: Colors.white.withValues(alpha: .18)),
        ),
        child: ChbpLogo(size: compact ? 54 : 92),
      );
      final copy = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            words.$1,
            style: const TextStyle(
              color: Color(0xFFD4AA68),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            words.$2,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 27 : 37,
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -.7,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            words.$3,
            style: TextStyle(
              color: const Color(0xFFD0DDEA),
              fontSize: compact ? 14 : 16,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: onVideos,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFD4AA68),
                  foregroundColor: const Color(0xFF071321),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(words.$4),
              ),
              OutlinedButton.icon(
                onPressed: onLive,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: .5)),
                ),
                icon: const Icon(Icons.live_tv_outlined),
                label: Text(words.$5),
              ),
            ],
          ),
        ],
      );
      return ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF071321), Color(0xFF12365D), Color(0xFF1C4B73)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -85,
                top: -125,
                child: Container(
                  width: 300,
                  height: 300,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white12, width: 34),
                  ),
                ),
              ),
              Positioned(
                right: 90,
                bottom: -145,
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFD4AA68).withValues(alpha: .06),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.all(compact ? 22 : 36),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [logo, const SizedBox(height: 22), copy],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 660),
                              child: copy,
                            ),
                          ),
                          const SizedBox(width: 32),
                          logo,
                        ],
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
