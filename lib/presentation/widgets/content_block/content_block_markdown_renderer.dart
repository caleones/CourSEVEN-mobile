import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';

class ContentBlockMarkdownRenderer extends StatelessWidget {
  final String markdown;
  final String placeholder;

  const ContentBlockMarkdownRenderer({
    super.key,
    required this.markdown,
    this.placeholder = 'Escribe contenido en este bloque…',
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (markdown.trim().isEmpty) {
      return Text(
        placeholder,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          fontStyle: FontStyle.italic,
        ),
      );
    }

    return MarkdownBody(
      data: markdown,
      selectable: false,
      shrinkWrap: true,
      styleSheet: MarkdownStyleSheet.fromTheme(theme).copyWith(
        p: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        blockquote: theme.textTheme.bodyMedium?.copyWith(
          fontStyle: FontStyle.italic,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
        ),
        h1: theme.textTheme.headlineSmall,
        h2: theme.textTheme.titleLarge,
        h3: theme.textTheme.titleMedium,
        listBullet: theme.textTheme.bodyMedium,
      ),
    );
  }
}

