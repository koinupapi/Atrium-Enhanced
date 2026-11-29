import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/src/bindery/library_api.dart';
import '../lib/src/bindery/management_api.dart';

void main() {
  test('management sends only intended fields to configured server', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://bindery.example/base/', headers: {'X-Api-Key': 'test-key'}));
    addTearDown(() => dio.close());
    final requests = <RequestOptions>[];
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      requests.add(options);
      handler.resolve(Response(requestOptions: options, statusCode: 200, data: {}));
    }));
    final api = BinderyManagementApi(dio);
    await api.setMonitored(BinderyItem(BinderyCollection.author, {'id': 1, 'authorName': 'Author'}), false);
    await api.setMonitored(BinderyItem(BinderyCollection.book, {'id': 2, 'title': 'Book'}), true);
    await api.setMonitorNewItems(1, 'none');
    await api.refreshAuthor(1);
    expect(requests.map((r) => r.uri.path), ['/base/api/v1/author/1', '/base/api/v1/book/2', '/base/api/v1/author/1', '/base/api/v1/author/1/refresh']);
    expect(requests.map((r) => r.method), ['PUT', 'PUT', 'PUT', 'POST']);
    expect(requests[0].data, {'monitored': false});
    expect(requests[1].data, {'monitored': true});
    expect(requests[2].data, {'monitorNewItems': 'none'});
    expect(requests.every((r) => r.headers['X-Api-Key'] == 'test-key'), isTrue);
  });

  test('wanted pagination and series comparison use dedicated endpoints', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://bindery.example/'));
    addTearDown(() => dio.close());
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      if (options.path == 'api/v1/wanted/missing') {
        expect(options.queryParameters, {'limit': 40, 'offset': 40, 'search': 'test'});
        handler.resolve(Response(requestOptions: options, statusCode: 200, data: {'items': [], 'total': 40, 'offset': 40, 'limit': 40}));
      } else {
        expect(options.path, 'api/v1/series/3/hardcover-diff');
        handler.resolve(Response(requestOptions: options, statusCode: 200, data: {'missingCount': 13}));
      }
    }));
    final api = BinderyManagementApi(dio);
    expect((await api.wanted(offset: 40, search: 'test')).total, 40);
    expect(await api.missingSeriesCount(3), 13);
  });

  test('series fill explicitly selects format and reports skipped counts', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://bindery.example/'));
    addTearDown(() => dio.close());
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.path, 'api/v1/series/3/fill');
      expect(options.method, 'POST');
      expect(options.data, {'mediaType': 'ebook'});
      handler.resolve(Response(requestOptions: options, statusCode: 200, data: {'queued': 10, 'skippedByProfile': 2, 'skippedSplitParts': 1}));
    }));
    final result = await BinderyManagementApi(dio).fillSeries(3, 'ebook');
    expect(result.queued, 10);
    expect(result.skippedByProfile, 2);
    expect(result.skippedSplitParts, 1);
    expect(() => SeriesFillResult.fromJson({}), throwsFormatException);
  });
}
