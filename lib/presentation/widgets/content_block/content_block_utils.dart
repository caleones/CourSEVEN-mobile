import '../../../domain/models/content_block.dart';

String readBlockMarkdown(ContentBlock block) {
  final data = block.data;
  final markdown = data['markdown'];
  if (markdown is String) {
    return markdown;
  }
  if (markdown != null) {
    return markdown.toString();
  }

  final legacyContent = data['content'];
  if (legacyContent is String) {
    return legacyContent;
  }
  if (legacyContent != null) {
    return legacyContent.toString();
  }

  return '';
}
