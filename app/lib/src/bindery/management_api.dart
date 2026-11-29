import 'package:dio/dio.dart';

import 'library_api.dart';

class BinderyManagementApi {
  BinderyManagementApi(this.dio);
  final Dio dio;

  Future<void> setMonitored(BinderyItem item, bool monitored) async {
    if (item.kind == BinderyCollection.series) {
      throw ArgumentError('Expected author or book');
    }
    await dio.put<dynamic>('api/v1/${item.kind.name}/${item.id}',
      data: {'monitored': monitored});
  }

  Future<void> setMonitorNewItems(int authorId, String mode) async {
    if (!const ['all', 'none'].contains(mode)) {
      throw ArgumentError('Invalid new-item policy');
    }
    await dio.put<dynamic>('api/v1/author/$authorId',
      data: {'monitorNewItems': mode});
  }

  Future<void> refreshAuthor(int id) async {
    await dio.post<dynamic>('api/v1/author/$id/refresh');
  }

  Future<BinderyPage> wanted({int offset = 0, String search = ''}) async {
    final response = await dio.get<dynamic>('api/v1/wanted/missing',
      queryParameters: {'limit': 40, 'offset': offset,
        if (search.isNotEmpty) 'search': search});
    final page = BinderyPage.fromJson(BinderyCollection.book, response.data);
    if (page.offset != offset) {
      throw const FormatException('Unexpected wanted page offset');
    }
    return page;
  }

  Future<int> missingSeriesCount(int id) async {
    final response = await dio.get<dynamic>('api/v1/series/$id/hardcover-diff');
    final data = response.data;
    if (data is! Map || data['missingCount'] is! int ||
        (data['missingCount'] as int) < 0) {
      throw const FormatException('Invalid series comparison');
    }
    return data['missingCount'] as int;
  }

  Future<SeriesFillResult> fillSeries(int id, String mediaType) async {
    if (!const ['ebook', 'audiobook', 'both'].contains(mediaType)) {
      throw ArgumentError('Invalid series format');
    }
    final response = await dio.post<dynamic>('api/v1/series/$id/fill',
      data: {'mediaType': mediaType});
    return SeriesFillResult.fromJson(response.data);
  }
}

class SeriesFillResult {
  SeriesFillResult.fromJson(Object? data) {
    if (data is! Map || data['queued'] is! int ||
        data['skippedByProfile'] is! int || data['skippedSplitParts'] is! int) {
      throw const FormatException('Invalid series fill response');
    }
    queued = data['queued'] as int;
    skippedByProfile = data['skippedByProfile'] as int;
    skippedSplitParts = data['skippedSplitParts'] as int;
  }
  late final int queued;
  late final int skippedByProfile;
  late final int skippedSplitParts;
}
