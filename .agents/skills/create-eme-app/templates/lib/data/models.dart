/// One row of a mediadb table. Wrap it in a class with typed getters for each
/// table the app uses.
class MediaRecord {
  const MediaRecord(this.values);

  final Map<String, dynamic> values;

  String get id => '${values['id'] ?? ''}';

  /// A field as text. List fields hold `{id, name}`, and names can be a map
  /// per language; both give their readable name.
  String text(String field, {String language = 'en'}) {
    var value = values[field];
    if (value is Map && value.containsKey('name')) value = value['name'];
    if (value is Map) value = value[language] ?? value.values.firstOrNull;
    return value?.toString() ?? '';
  }
}

class RecordPage {
  const RecordPage({
    required this.records,
    required this.page,
    required this.pages,
    required this.total,
  });

  final List<MediaRecord> records;
  final int page;
  final int pages;
  final int total;

  bool get hasMore => page < pages;
}
