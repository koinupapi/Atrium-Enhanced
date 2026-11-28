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
  String get foreignId => kind == BinderyCollection.series ? _string('foreignId') : _string(kind == BinderyCollection.author
      ? 'foreignAuthorId' : 'foreignBookId');
  String get title => _string(kind == BinderyCollection.author
      ? 'authorName' : 'title');
  String get image => _string('imageUrl');
  String get _libraryKey => kind == BinderyCollection.author
      ? 'libraryAuthorId' : 'libraryBookId';
  int? get libraryId => kind == BinderyCollection.series ? null : data[_libraryKey] is int ? data[_libraryKey] as int : null;
  String _string(String key) => data[key] is String ? data[key] as String : '';
  Map<String, dynamic> authorRequest({
    required bool searchOnAdd,
    String? mediaType,
    String? monitorMode,
    int? monitorLatestCount,
    String? monitorNewItems,
    int? metadataProfileId,
    int? rootFolderId,
    int? audiobookRootFolderId,
    int? qualityProfileId,
    bool qualityProfileChanged = false,
  }) {
    if (kind != BinderyCollection.author) throw StateError('Not an author');
    return {
      'foreignAuthorId': foreignId,
      'authorName': title,
      'monitored': true,
      'searchOnAdd': searchOnAdd,
      if (mediaType != null) 'mediaType': mediaType,
      if (monitorMode != null) 'monitorMode': monitorMode,
      if (monitorLatestCount != null) 'monitorLatestCount': monitorLatestCount,
      if (monitorNewItems != null) 'monitorNewItems': monitorNewItems,
      if (metadataProfileId != null) 'metadataProfileId': metadataProfileId,
      if (rootFolderId != null) 'rootFolderId': rootFolderId,
      if (audiobookRootFolderId != null) 'audiobookRootFolderId': audiobookRootFolderId,
      if (qualityProfileChanged) 'qualityProfileId': qualityProfileId,
    };
  }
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
    if (term.trim().isEmpty) return [];
    final response = await dio.get<dynamic>(kind == BinderyCollection.series ? 'api/v1/series/hardcover/search' : 'api/v1/search/${kind.name}',
      queryParameters: {'term': term.trim()});
    final rows = response.data;
    if (rows is! List) throw const FormatException('Invalid metadata response');
    return rows.map((row) {
      if (row is! Map) throw const FormatException('Invalid metadata row');
      return BinderyDiscoveryResult(kind, Map<String, dynamic>.from(row));
    }).toList();
  }
  Future<BinderyItem> addSeries(BinderyDiscoveryResult result) async {
    if (result.kind != BinderyCollection.series) throw ArgumentError('Not a series');
    final response = await dio.post<dynamic>('api/v1/series', data: {
      'hardcover': {for (final key in ['foreignId', 'providerId', 'slug', 'title', 'authorName', 'bookCount']) if (result.data.containsKey(key)) key: result.data[key]},
    });
    return BinderyItem(BinderyCollection.series, Map<String, dynamic>.from(response.data as Map));
  }
  Future<String?> setting(String key) async {
    final response = await dio.get<dynamic>('api/v1/setting/$key');
    final data = response.data;
    if (data is! Map) throw const FormatException('Invalid setting');
    return data['value']?.toString();
  }
  Future<List<Map<String, dynamic>>> profiles(String resource) async {
    if (!['metadataprofile', 'qualityprofile', 'rootfolder'].contains(resource)) {
      throw ArgumentError('Unsupported profile resource');
    }
    final response = await dio.get<dynamic>('api/v1/$resource');
    if (response.data is! List) throw const FormatException('Invalid profile list');
    return (response.data as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }
  Future<BinderyItem> addAuthor(Map<String, dynamic> request) async {
    final response = await dio.post<dynamic>('api/v1/author', data: request);
    if (response.data is! Map) throw const FormatException('Invalid added author');
    return BinderyItem(BinderyCollection.author, Map<String, dynamic>.from(response.data as Map));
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
