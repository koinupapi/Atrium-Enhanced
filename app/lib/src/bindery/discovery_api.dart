import 'package:dio/dio.dart';

import 'library_api.dart';

/// Metadata identifiers are not local database IDs.
class BinderyDiscoveryResult {
  BinderyDiscoveryResult(this.kind, this.data) {
    if (foreignId.isEmpty || title.isEmpty) {
      throw const FormatException('Invalid metadata result');
    }
  }
  final BinderyCollection kind;
  final Map<String, dynamic> data;
  String get foreignId => _string(kind == BinderyCollection.author
      ? 'foreignAuthorId' : 'foreignBookId');
  String get title => _string(kind == BinderyCollection.author
      ? 'authorName' : 'title');
  String get image => _string('imageUrl');
  String get _libraryKey => kind == BinderyCollection.author
      ? 'libraryAuthorId' : 'libraryBookId';
  int? get libraryId => data[_libraryKey] is int ? data[_libraryKey] as int : null;
  String _string(String key) => data[key] is String ? data[key] as String : '';
  Map<String, dynamic> bookRequest({String mediaType = '', required bool searchOnAdd}) {
    if (kind != BinderyCollection.book) throw StateError('Not a book');
    final author = data['author'];
    return {
      'foreignBookId': foreignId,
      'foreignAuthorId': author is Map ? author['foreignAuthorId'] ?? '' : '',
      'authorName': author is Map ? author['authorName'] ?? '' : '',
      'searchOnAdd': searchOnAdd,
      if (mediaType.isNotEmpty) 'mediaType': mediaType,
    };
  }
}

class BinderyDiscoveryApi {
  BinderyDiscoveryApi(this.dio);
  final Dio dio;
  Future<List<BinderyDiscoveryResult>> search(BinderyCollection kind, String term) async {
    if (kind == BinderyCollection.series) throw ArgumentError('Series uses a separate API');
    if (term.trim().isEmpty) return [];
    final response = await dio.get<dynamic>('api/v1/search/${kind.name}',
      queryParameters: {'term': term.trim()});
    final rows = response.data;
    if (rows is! List) throw const FormatException('Invalid metadata response');
    return rows.map((row) {
      if (row is! Map) throw const FormatException('Invalid metadata row');
      return BinderyDiscoveryResult(kind, Map<String, dynamic>.from(row));
    }).toList();
  }
  Future<BinderyItem> addBook(BinderyDiscoveryResult result, {
    String mediaType = '', required bool searchOnAdd,
  }) async {
    final response = await dio.post<dynamic>('api/v1/author/book',
      data: result.bookRequest(mediaType: mediaType, searchOnAdd: searchOnAdd));
    if (response.data is! Map) throw const FormatException('Invalid added book');
    return BinderyItem(BinderyCollection.book, Map<String, dynamic>.from(response.data as Map));
  }
}
