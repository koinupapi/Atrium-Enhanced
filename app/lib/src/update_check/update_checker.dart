import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';

import 'enhanced_release.dart';
import 'enhanced_download.dart';
import '../preferences.dart';
import 'update_check_state.dart';

/// A plain Dio for the GitHub API, no per-instance auth. Overridden in tests.
final Provider<Dio> githubDioProvider = Provider<Dio>((Ref ref) {
  return Dio(
    BaseOptions(
      baseUrl: 'https://api.github.com/',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: const <String, String>{'Accept': 'application/vnd.github+json'},
    ),
  );
});

final NotifierProvider<UpdateChecker, UpdateCheckState> updateCheckProvider =
    NotifierProvider<UpdateChecker, UpdateCheckState>(UpdateChecker.new);

/// Extracts the "What's new" section from a GitHub release body: the text after
/// a line equal to "## What's new" up to the next "## " heading. Returns null
/// when the marker is absent or the section is empty.
String? extractWhatsNew(String body) {
  final List<String> lines = body.split('\n');
  int start = -1;
  for (int i = 0; i < lines.length; i++) {
    if (lines[i].trim() == "## What's new") {
      start = i + 1;
      break;
    }
  }
  if (start == -1) return null;
  int end = lines.length;
  for (int i = start; i < lines.length; i++) {
    if (lines[i].startsWith('## ')) {
      end = i;
      break;
    }
  }
  final String section = lines.sublist(start, end).join('\n').trim();
  return section.isEmpty ? null : section;
}

/// Checks GitHub for a newer release, only when [check] is called. Never
/// fetches on construction; [build] only reads the persisted last result.
class UpdateChecker extends Notifier<UpdateCheckState> {
  Box<String> get _box => ref.read(settingsBoxProvider);
  String get cacheKey => 'enhanced.release.$branch';
  String get branch => _box.get('enhanced.branch') ?? 'rmg';
  EnhancedRelease? release;
  int? installed;
  String? diagnostic;
  EnhancedReleaseRepository get repository => EnhancedReleaseRepository(ref.read(githubDioProvider));

  @override
  UpdateCheckState build() {
    final raw = _box.get(cacheKey);
    if (raw == null) return const UpdateCheckState();
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final latest = EnhancedRelease.parse(data['release'] as Map<String, dynamic>);
      if (latest == null || latest.branch != branch) return const UpdateCheckState();
      release = latest;
      // A fresh check reads Android's actual version before offering installation.
      return UpdateCheckState(latestVersion: latest.build.toString(),
        releaseUrl: latest.page, latestNotes: latest.notes,
        latestDate: latest.date.split('T').first, newerBuild: false,
        checkedAt: DateTime.tryParse(data['checkedAt'] as String));
    } catch (_) {
      return const UpdateCheckState();
    }
  }

  Future<List<String>> branches() => repository.branches();

  Future<void> selectBranch(String value) async {
    if (!EnhancedRelease.allowedBranch(value)) return;
    await _box.put('enhanced.branch', value);
    release = null;
    state = const UpdateCheckState();
    await check();
  }

  Future<void> check() async {
    if (state.status == UpdateStatus.checking) return;
    state = state.copyWith(status: UpdateStatus.checking);
    try {
      installed = await EnhancedDownload.installedBuild();
      release = await repository.latest(branch);
      final latest = release;
      diagnostic = latest == null ? 'No APK releases for $branch.' :
          'Latest release for $branch: build ${latest.build}. Installed: $installed.';
      final newer = latest != null && latest.build > installed!;
      if (latest == null) {
        await _box.delete(cacheKey);
      } else {
        await _box.put(cacheKey, jsonEncode({
          'checkedAt': DateTime.now().toIso8601String(),
          'release': {
            'tag_name': 'enhanced-${latest.build}', 'body': latest.notes,
            'html_url': latest.page, 'published_at': latest.date,
            'assets': [{'name': 'Atrium-Enhanced-${latest.build}.apk',
              'browser_download_url': latest.url, 'digest': latest.digest, 'size': latest.size}]
          }
        }));
      }
      state = UpdateCheckState(
        status: newer ? UpdateStatus.updateAvailable : UpdateStatus.upToDate,
        latestVersion: latest?.build.toString(),
        releaseUrl: latest?.page,
        checkedAt: DateTime.now(),
        latestNotes: latest?.notes,
        latestDate: latest?.date.split('T').first,
        newerBuild: newer,
      );
    } catch (error) {
      diagnostic = EnhancedReleaseRepository.describeError(error);
      state = state.copyWith(status: UpdateStatus.error);
    }
  }
}
