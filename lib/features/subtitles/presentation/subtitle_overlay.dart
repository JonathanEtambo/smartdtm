import 'package:flutter/material.dart';

class SubtitleOverlay extends StatelessWidget {
  const SubtitleOverlay({super.key, required this.text});
  final String? text;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 180),
    child: text == null || text!.trim().isEmpty
        ? const SizedBox.shrink(key: ValueKey('empty-subtitle'))
        : Center(
            key: ValueKey(text),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 760),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: .76),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                text!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.25,
                ),
              ),
            ),
          ),
  );
}
