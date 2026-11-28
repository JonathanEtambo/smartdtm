import 'package:flutter/material.dart';
import '../../../app/theme/app_colors.dart';
import '../data/local_bible_store.dart';

/// Card sizes follow the available width and the system text scale.
class BibleBookGrid extends StatelessWidget {
  const BibleBookGrid({
    super.key,
    required this.label,
    required this.books,
    required this.selectedCode,
    required this.onSelected,
  });
  final String label, selectedCode;
  final List<BibleBook> books;
  final ValueChanged<BibleBook> onSelected;

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '${books.length} livres',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) {
              final scale = MediaQuery.textScalerOf(context).scale(1);
              final minimum = scale > 1.4
                  ? 176.0
                  : scale > 1.15
                  ? 158.0
                  : 134.0;
              final columns = ((box.maxWidth + 10) / (minimum + 10))
                  .floor()
                  .clamp(1, 7);
              final width = (box.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final book in books)
                    SizedBox(
                      width: width,
                      child: Material(
                        color: scheme.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(
                            color: book.code == selectedCode
                                ? AppColors.premiumGold
                                : scheme.outlineVariant,
                          ),
                        ),
                        child: InkWell(
                          key: Key('bible-book-${book.code}'),
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => onSelected(book),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 64),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 10,
                              ),
                              child: Center(
                                child: Text(
                                  book.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: book.code == selectedCode
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class BibleChapterGrid extends StatelessWidget {
  const BibleChapterGrid({
    super.key,
    required this.chapterCount,
    required this.selectedChapter,
    required this.onSelected,
  });
  final int chapterCount, selectedChapter;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scheme = Theme.of(context).colorScheme;
      final scale = MediaQuery.textScalerOf(context).scale(1);
      final size = scale > 1.4 ? 60.0 : 54.0;
      final columns = ((box.maxWidth + 8) / (size + 8)).floor().clamp(1, 14);
      final width = ((box.maxWidth - (columns - 1) * 8) / columns).clamp(
        48.0,
        64.0,
      );
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var n = 1; n <= chapterCount; n++)
            SizedBox(
              width: width,
              height: width,
              child: Material(
                color: n == selectedChapter
                    ? AppColors.deepNavy
                    : scheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: n == selectedChapter
                        ? AppColors.premiumGold
                        : scheme.outlineVariant,
                  ),
                ),
                child: InkWell(
                  key: Key('bible-chapter-$n'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onSelected(n),
                  child: Center(
                    child: Text(
                      '$n',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: n == selectedChapter
                            ? Colors.white
                            : scheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
