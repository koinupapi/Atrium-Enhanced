import 'dart:typed_data';

import 'package:dio/dio.dart';

enum BinderyCollection {
  author('Authors'), book('Books'), series('Series');
  const BinderyCollection(this.label);
  final String label;
}

class BinderyItem {
  BinderyItem(this.kind, this.data) {
    if (data['id'] is! int || title.isEmpty) {
      throw const FormatException('Invalid Bindery item');
    }
  }
  final BinderyCollection kind;
  final Map<String, dynamic> data;
  int get id => data['id'] as int;
  String field(String key) => data[key] is String ? data[key] as String : '';
  String get title => field(kind == BinderyCollection.author ? 'authorName' : 'title');
  String get image => field('imageUrl');
  String get description => field('description');
  String get subtitle {
    if (kind == BinderyCollection.author) {
      final stats = data['statistics'];
      if (stats is Map) return '${stats['availableBookCount'] ?? 0} / ${stats['bookCount'] ?? 0} books available';
    }
    if (kind == BinderyCollection.series) return '${books.length} books';
    final author = data['author'];
    return [
      if (author is Map && author['authorName'] is String) author['authorName'],
      if (field('mediaType').isNotEmpty) field('mediaType'),
      if (field('status').isNotEmpty) field('status'),
      if (field('status') == 'wanted' && (field('ebookFilePath').isNotEmpty || field('audiobookFilePath').isNotEmpty)) 'Partly available',
    ].join(' • ');
  }
  List<BinderyItem> get books {
    final rows = data['books'];
    if (rows is! List) return [];
    return rows.map((row) => kind == BinderyCollection.series && row is Map ? row['book'] : row)
        .whereType<Map>().map((row) => BinderyItem(BinderyCollection.book, Map<String, dynamic>.from(row))).toList();
  }
}

class BinderyPage {
  BinderyPage.fromJson(BinderyCollection kind, Object? json) {
    if (json is! Map || json['items'] is! List || json['total'] is! int ||
        json['offset'] is! int || json['limit'] is! int) {
      throw const FormatException('Invalid Bindery page');
    }
    items = (json['items'] as List).map((row) {
      if (row is! Map) throw const FormatException('Invalid Bindery row');
      return BinderyItem(kind, Map<String, dynamic>.from(row));
    }).toList();
    total = json['total'] as int;
    offset = json['offset'] as int;
    if (offset < 0 || total < 0 || (json['limit'] as int) <= 0) {
      throw const FormatException('Invalid Bindery pagination');
    }
  }
  late final List<BinderyItem> items;
  late final int total;
  late final int offset;
  int get nextOffset => offset + items.length;
  bool get hasMore => items.isNotEmpty && nextOffset < total;
}

class BinderyLibraryApi {
  BinderyLibraryApi(this.dio);
  final Dio dio;
  Future<BinderyPage> list(BinderyCollection kind, {int offset = 0,
    String search = '', String status = '', String mediaType = '', String monitored = ''}) async {
    final response = await dio.get<dynamic>('api/v1/${kind.name}', queryParameters: {
      'limit': 40, 'offset': offset,
      if (kind != BinderyCollection.series && search.isNotEmpty) 'search': search,
      if (kind == BinderyCollection.book && status.isNotEmpty) 'status': status,
      if (kind == BinderyCollection.book && mediaType.isNotEmpty) 'mediaType': mediaType,
      if (kind != BinderyCollection.series && monitored.isNotEmpty) 'monitored': monitored,
    });
    final page = BinderyPage.fromJson(kind, response.data);
    if (page.offset != offset) throw const FormatException('Unexpected Bindery page offset');
    return page;
  }
  Future<BinderyItem> detail(BinderyCollection kind, int id) async {
    final response = await dio.get<dynamic>('api/v1/${kind.name}/$id');
    final data = response.data;
    if (data is! Map) throw const FormatException('Invalid Bindery detail');
    return BinderyItem(kind, Map<String, dynamic>.from(data));
  }
  // Never send instance credentials to an image provider. Only use the
  // configured Bindery server's image proxy, with redirects disabled.
  static String? imageReference(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null || raw.isEmpty) return null;
    if (!uri.hasScheme && !uri.hasAuthority && uri.path.endsWith('/api/v1/images')) {
      return uri.queryParameters['url'];
    }
    if (uri.scheme == 'https' || uri.scheme == 'http' || uri.scheme == 'bindery-cover') return raw;
    return null;
  }
  Future<Uint8List?> cover(String raw) async {
    final reference = imageReference(raw);
    if (reference == null || reference.isEmpty) return null;
    final response = await dio.get<List<int>>('api/v1/images',
      queryParameters: {'url': reference},
      options: Options(responseType: ResponseType.bytes, followRedirects: false));
    final bytes = response.data;
    return bytes == null || bytes.isEmpty ? null : Uint8List.fromList(bytes);
  }
}
