import 'package:flutter_test/flutter_test.dart';
import '../lib/src/bindery/library_api.dart';

void main() {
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
