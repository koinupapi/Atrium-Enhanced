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
}
