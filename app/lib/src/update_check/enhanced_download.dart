import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'enhanced_release.dart';

class EnhancedDownload {
  static const channel = MethodChannel('app.atrium/enhanced_updates');
  static Future<int> installedBuild() async =>
      (await channel.invokeMethod<int>('installedBuild'))!;
  static Future<bool> install(String path) async =>
      (await channel.invokeMethod<bool>('install', {'path': path})) ?? false;

  Future<String> download(EnhancedRelease release, CancelToken token,
      void Function(int, int) progress) async {
    final directory = (await channel.invokeMethod<String>('cacheDirectory'))!;
    final target = File('$directory/Atrium-Enhanced-${release.build}.apk');
    final part = File('${target.path}.part');
    final dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60)));
    try {
      await dio.download(release.url, part.path, cancelToken: token,
          onReceiveProgress: progress);
      final size = await part.length();
      if (size == 0 || (release.size > 0 && size != release.size)) {
        throw StateError('APK size mismatch');
      }
      if (release.digest.isNotEmpty) {
        final actual = await channel.invokeMethod<String>('sha256', {'path': part.path});
        if ('sha256:$actual' != release.digest.toLowerCase()) {
          throw StateError('APK checksum mismatch');
        }
      }
      if (token.isCancelled) throw StateError('Download cancelled');
      return (await part.rename(target.path)).path;
    } finally {
      dio.close(force: true);
      if (await part.exists()) await part.delete();
    }
  }
}
