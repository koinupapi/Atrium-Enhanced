import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/src/bindery/discovery_api.dart';
import '../lib/src/bindery/library_api.dart';

void main() {
  test('metadata IDs remain separate from local library IDs', () {
    final result = BinderyDiscoveryResult(BinderyCollection.book, {
      'foreignBookId': 'OL123W', 'title': 'Book', 'libraryBookId': 42,
      'author': {'foreignAuthorId': 'OL456A', 'authorName': 'Author'},
    });
    expect(result.libraryId, 42);
    expect(result.bookRequest(searchOnAdd: false), {
      'foreignBookId': 'OL123W', 'foreignAuthorId': 'OL456A',
      'authorName': 'Author', 'searchOnAdd': false,
    });
    expect(result.bookRequest(mediaType: 'ebook', searchOnAdd: true)['mediaType'], 'ebook');
  });
  test('missing author metadata is left for server resolution', () {
    final result = BinderyDiscoveryResult(BinderyCollection.book, {
      'foreignBookId': 'provider:123', 'title': 'Book',
    });
    expect(result.libraryId, isNull);
    expect(result.bookRequest(searchOnAdd: false)['foreignAuthorId'], '');
  });
  test('author defaults remain omitted unless explicitly overridden', () {
    final author = BinderyDiscoveryResult(BinderyCollection.author, {
      'foreignAuthorId': 'author:1', 'authorName': 'Author',
    });
    final defaults = author.authorRequest(searchOnAdd: false);
    expect(defaults.containsKey('qualityProfileId'), isFalse);
    expect(defaults.containsKey('mediaType'), isFalse);
    final selected = author.authorRequest(searchOnAdd: false,
      qualityProfileChanged: true, monitorMode: 'latest', monitorLatestCount: 3,
      metadataProfileId: 2, rootFolderId: 4);
    expect(selected.containsKey('qualityProfileId'), isTrue);
    expect(selected['qualityProfileId'], isNull);
    expect(selected['monitorLatestCount'], 3);
    expect(selected['metadataProfileId'], 2);
    expect(selected['rootFolderId'], 4);
  });
  test('series metadata identifier is not a local ID', () {
    final series = BinderyDiscoveryResult(BinderyCollection.series, {
      'foreignId': 'hc-series:123', 'title': 'Series', 'bookCount': 4,
    });
    expect(series.foreignId, 'hc-series:123');
    expect(series.libraryId, isNull);
    expect(series.title, 'Series');
  });
  test('series search and creation use documented routes and payload', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8787/'));
    addTearDown(() => dio.close());
    final requests = <RequestOptions>[];
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      requests.add(options);
      handler.resolve(Response(requestOptions: options, data: options.method == 'GET'
        ? [{'foreignId': 'hc-series:123', 'title': 'Series', 'providerId': '123', 'bookCount': 4}]
        : {'id': 7, 'title': 'Series'}));
    }));
    final api = BinderyDiscoveryApi(dio);
    final results = await api.search(BinderyCollection.series, ' Series ');
    expect(requests.first.path, 'api/v1/series/hardcover/search');
    expect(requests.first.queryParameters['term'], 'Series');
    final added = await api.addSeries(results.single);
    expect(added.id, 7);
    expect(requests.last.path, 'api/v1/series');
    expect(requests.last.data, {'hardcover': {
      'foreignId': 'hc-series:123', 'title': 'Series', 'providerId': '123', 'bookCount': 4,
    }});
  });
}
