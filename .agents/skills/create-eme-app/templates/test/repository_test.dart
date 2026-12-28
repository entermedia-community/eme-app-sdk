import 'package:dio/dio.dart';
import 'package:eme_app_sdk/eme_app_sdk.dart' show SignedTokenProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:{{PACKAGE}}/core/api_client.dart';
import 'package:{{PACKAGE}}/data/repository.dart';

class FakeSigner extends SignedTokenProvider {
  var signed = 0;

  @override
  Future<Map<String, String>> headers() async => {'X-token': 'token$signed'};
  @override
  Future<void> clear() async => signed++;
}

void main() {
  late List<RequestOptions> requests;

  /// A repository whose server answers with [replies], one per request.
  Repository repository(List<(int, String)> replies) {
    requests = [];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final (status, body) = replies[requests.length];
          requests.add(options);
          handler.resolve(
            Response<String>(
              requestOptions: options,
              statusCode: status,
              data: body,
            ),
          );
        },
      ),
    );
    return Repository(
      ApiClient(serverUrl: 'http://server', dio: dio, signer: FakeSigner()),
    );
  }

  test('search returns the rows and page count', () async {
    final page = await repository([
      (
        200,
        '{"response":{"status":"ok","totalhits":3,"pages":2},'
            '"results":[{"id":"52","name":{"en":"Blue"}}]}',
      ),
    ]).search('color', pageSize: 2);
    expect(page.records.single.text('name'), 'Blue');
    expect((page.total, page.hasMore), (3, true));
    expect(
      requests.single.path,
      'http://server/site/mediadb/services/lists/search/color',
    );
  });

  test('a rejected signature is signed again once', () async {
    final row = await repository([
      (401, '{}'),
      (200, '{"response":{"status":"ok"},"data":{"id":"52"}}'),
    ]).load('color', '52');
    expect(row?.id, '52');
    expect(requests.map((r) => r.headers['X-token']), ['token0', 'token1']);
  });

  test('errors are thrown, not hidden', () async {
    for (final reply in [
      (500, '<html></html>'),
      (200, '<html></html>'),
      (200, '{"response":{"status":"error","details":"No such table"}}'),
    ]) {
      await expectLater(
        repository([reply]).search('color'),
        throwsA(isA<ApiException>()),
      );
    }
  });
}
