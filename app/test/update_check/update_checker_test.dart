import 'package:atrium/src/update_check/enhanced_release.dart';
import 'package:atrium/src/update_check/update_checker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import '../support/fake_http_client_adapter.dart';

Map<String, dynamic> release(int build, String branch) => {
  'tag_name': 'enhanced-$build',
  'body': 'Branch: $branch\nBuild: $build',
  'assets': [{
    'name': 'Atrium-Enhanced-$build.apk',
    'browser_download_url': 'https://github.com/koinupapi/Atrium-Enhanced/releases/download/enhanced-$build/Atrium-Enhanced-$build.apk',
    'size': 100,
  }],
};

void main() {
  test('parses signed release metadata', () {
    final result = EnhancedRelease.parse(release(12, 'rmg'));
    expect(result?.build, 12);
    expect(result?.branch, 'rmg');
  });
  test('rejects upstream branches, drafts and unexpected asset URLs', () {
    expect(EnhancedRelease.parse(release(12, 'main')), isNull);
    expect(EnhancedRelease.parse({...release(12, 'rmg'), 'draft': true}), isNull);
    expect(EnhancedRelease.parse({...release(12, 'rmg'), 'assets': [
      {'name': 'Atrium-Enhanced-12.apk', 'browser_download_url': 'https://example.com/file.apk'}
    ]}), isNull);
  });
  test('selects highest numeric build on requested branch', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://api.github.com/'));
    dio.httpClientAdapter = FakeHttpClientAdapter((_) => (status: 200, data: [
      release(9, 'rmg'), release(10, 'rmg'), release(99, 'feature/test')
    ]));
    expect((await EnhancedReleaseRepository(dio).latest('rmg'))?.build, 10);
    expect(await EnhancedReleaseRepository(dio).latest('fix/missing'), isNull);
  });
  test('extracts changelog section', () {
    expect(extractWhatsNew("Intro\n## What's new\nFeature\n## APK\nOther"), 'Feature');
    expect(extractWhatsNew('No headings'), isNull);
  });
}
