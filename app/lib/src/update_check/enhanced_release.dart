import 'package:dio/dio.dart';

class EnhancedRelease {
  const EnhancedRelease(this.build, this.branch, this.url, this.page,
      this.digest, this.notes, this.date, this.size);
  final int build;
  final String branch, url, page, digest, notes, date;
  final int size;

  static EnhancedRelease? parse(Map<String, dynamic> data) {
    if (data['draft'] == true) return null;
    final match = RegExp(r'^enhanced-(\d+)$').firstMatch(data['tag_name'] as String? ?? '');
    if (match == null) return null;
    final build = int.parse(match.group(1)!);
    final notes = data['body'] as String? ?? '';
    final branch = RegExp(r'^Branch: (.+)$', multiLine: true).firstMatch(notes)?.group(1)?.trim();
    if (branch == null || !allowedBranch(branch)) return null;
    for (final raw in data['assets'] as List? ?? []) {
      final asset = Map<String, dynamic>.from(raw as Map);
      if (asset['name'] != 'Atrium-Enhanced-$build.apk') continue;
      final url = asset['browser_download_url'] as String? ?? '';
      if (url != 'https://github.com/koinupapi/Atrium-Enhanced/releases/download/enhanced-$build/Atrium-Enhanced-$build.apk') continue;
      return EnhancedRelease(build, branch, url, data['html_url'] as String? ?? '',
          asset['digest'] as String? ?? '', notes, data['published_at'] as String? ?? '',
          asset['size'] as int? ?? 0);
    }
    return null;
  }

  static bool allowedBranch(String branch) => branch == 'rmg' ||
      ['feature/', 'fix/', 'refactor/'].any(branch.startsWith);
}

class EnhancedReleaseRepository {
  EnhancedReleaseRepository(this.dio);
  final Dio dio;
  static const repo = 'repos/koinupapi/Atrium-Enhanced';

  Future<List<dynamic>> _pages(String endpoint) async {
    final items = <dynamic>[];
    for (var page = 1; ; page++) {
      final response = await dio.get<List<dynamic>>('$repo/$endpoint',
          queryParameters: {'per_page': 100, 'page': page});
      final batch = response.data ?? [];
      items.addAll(batch);
      if (batch.length < 100) return items;
    }
  }

  Future<List<String>> branches() async {
    final names = (await _pages('branches')).map((e) => e['name'] as String)
        .where(EnhancedRelease.allowedBranch).toSet()..add('rmg');
    return names.toList()..sort((a,b) => a == b ? 0 : a == 'rmg' ? -1 : b == 'rmg' ? 1 : a.compareTo(b));
  }

  Future<EnhancedRelease?> latest(String branch) async {
    final releases = (await _pages('releases'))
        .map((e) => EnhancedRelease.parse(Map<String,dynamic>.from(e as Map)))
        .whereType<EnhancedRelease>().where((e) => e.branch == branch).toList()
      ..sort((a,b) => b.build.compareTo(a.build));
    return releases.isEmpty ? null : releases.first;
  }

  static String describeError(Object error) {
    if (error is DioException) {
      final response = error.response;
      final reset = int.tryParse(response?.headers.value('x-ratelimit-reset') ?? '');
      if (response?.headers.value('x-ratelimit-remaining') == '0' && reset != null) {
        return 'GitHub rate limit reached. Retry after ${DateTime.fromMillisecondsSinceEpoch(reset * 1000).toLocal()}.';
      }
      return 'GitHub request failed: ${response?.statusCode ?? error.type.name}';
    }
    return error.toString();
  }
}
