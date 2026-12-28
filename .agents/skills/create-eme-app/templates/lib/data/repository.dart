import '../core/api_client.dart';
import 'models.dart';

/// Reads and writes mediadb tables. All app data goes through here; mediadb is
/// the only database. The search terms are described in the server's
/// `mediadb-api` skill.
class Repository {
  const Repository(this._api);

  final ApiClient _api;

  static const allRecords = [
    {'field': 'id', 'operation': 'matches', 'value': '*'},
  ];

  Future<RecordPage> search(
    String table, {
    List<Map<String, dynamic>> terms = allRecords,
    int page = 1,
    int pageSize = 50,
  }) async {
    final json = await _api.postJson('lists/search/$table', {
      'page': '$page',
      'hitsperpage': '$pageSize',
      'query': {'terms': terms},
    });
    final info = json['response'] as Map<String, dynamic>? ?? const {};
    int number(String key) => int.tryParse('${info[key]}') ?? 0;
    return RecordPage(
      records: [
        for (final row in json['results'] as List? ?? const [])
          MediaRecord(row as Map<String, dynamic>),
      ],
      page: page,
      pages: number('pages'),
      total: number('totalhits'),
    );
  }

  /// The row, or null when there is none with this id.
  Future<MediaRecord?> load(String table, String id) async {
    final json = await _api.getJson(_row(table, id));
    final data = json['data'];
    return data is Map<String, dynamic> && data.isNotEmpty
        ? MediaRecord(data)
        : null;
  }

  /// Saves only the given [fields] and returns the row's id. When no row has
  /// this id the server creates one with an id of its own, so always use the
  /// returned id.
  Future<String> save(
    String table,
    String id,
    Map<String, dynamic> fields,
  ) async {
    final json = await _api.putJson(_row(table, id), fields);
    final saved = (json['response'] as Map?)?['id'];
    if (saved == null) throw const ApiException('The server did not save it');
    return '$saved';
  }

  Future<void> delete(String table, String id) => _api.delete(_row(table, id));

  static String _row(String table, String id) =>
      'lists/data/$table/${Uri.encodeComponent(id)}';
}
