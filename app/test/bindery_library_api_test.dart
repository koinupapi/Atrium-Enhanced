import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/src/bindery/library_api.dart';

void main() {
  test('list sends pagination and supported filters to configured server', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://bindery.example/base/', headers: {'X-Api-Key': 'test-key'}));
    addTearDown(() => dio.close());
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.uri.path, '/base/api/v1/book');
      expect(options.headers['X-Api-Key'], 'test-key');
      expect(options.queryParameters, {'limit': 40, 'offset': 40, 'search': 'test', 'status': 'wanted', 'mediaType': 'ebook', 'monitored': 'true'});
      handler.resolve(Response(requestOptions: options, data: {'items': [], 'total': 40, 'offset': 40, 'limit': 40}, statusCode: 200));
    }));
    final page = await BinderyLibraryApi(dio).list(BinderyCollection.book, offset: 40, search: 'test', status: 'wanted', mediaType: 'ebook', monitored: 'true');
    expect(page.hasMore, isFalse);
  });
  test('cover request stays on configured server and disables redirects', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://bindery.example/base/', headers: {'X-Api-Key': 'test-key'}));
    addTearDown(() => dio.close());
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      expect(options.uri.host, 'bindery.example');
      expect(options.uri.path, '/base/api/v1/images');
      expect(options.queryParameters['url'], 'https://external.example/cover.jpg');
      expect(options.followRedirects, isFalse);
      expect(options.headers['X-Api-Key'], 'test-key');
      handler.resolve(Response<List<int>>(requestOptions: options, data: [1, 2, 3], statusCode: 200));
    }));
    expect(await BinderyLibraryApi(dio).cover('https://external.example/cover.jpg'), [1, 2, 3]);
  });
  test('wanted book with a tracked format is partly available', () {
    final book = BinderyItem(BinderyCollection.book, {'id': 1, 'title': 'Book', 'status': 'wanted', 'ebookFilePath': '/books/book.epub'});
    expect(book.subtitle, contains('Partly available'));
  });
  test('author pagination uses returned offset and count', () {
    final page = BinderyPage.fromJson(BinderyCollection.author, {
      'items': [{'id': 1, 'authorName': 'Author', 'statistics': {'bookCount': 5, 'availableBookCount': 2}}],
      'total': 3, 'offset': 1, 'limit': 1,
    });
    expect(page.nextOffset, 2);
    expect(page.hasMore, isTrue);
    expect(page.items.single.subtitle, '2 / 5 books available');
  });
  test('empty and malformed pages', () {
    expect(BinderyPage.fromJson(BinderyCollection.book, {'items': [], 'total': 0, 'offset': 0, 'limit': 40}).hasMore, isFalse);
    expect(() => BinderyPage.fromJson(BinderyCollection.book, '<html>'), throwsFormatException);
    expect(() => BinderyPage.fromJson(BinderyCollection.book, {'items': [{}], 'total': 1, 'offset': 0, 'limit': 40}), throwsFormatException);
  });
  test('series links unwrap nested books', () {
    final series = BinderyItem(BinderyCollection.series, {'id': 1, 'title': 'Series', 'books': [
      {'bookId': 2, 'positionInSeries': '1', 'book': {'id': 2, 'title': 'Book'}},
      {'bookId': 3},
    ]});
    expect(series.books.single.title, 'Book');
  });
  test('image references stay on server proxy', () {
    expect(BinderyLibraryApi.imageReference('/base/api/v1/images?url=https%3A%2F%2Fexample.org%2Fcover.jpg'), 'https://example.org/cover.jpg');
    expect(BinderyLibraryApi.imageReference('bindery-cover:abc'), 'bindery-cover:abc');
    expect(BinderyLibraryApi.imageReference('//example.org/api/v1/images?url=x'), isNull);
    expect(BinderyLibraryApi.imageReference('/unrelated'), isNull);
  });
}
