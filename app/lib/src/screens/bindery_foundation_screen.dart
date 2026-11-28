import 'package:core_models/core_models.dart';
import 'package:core_networking/core_networking.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../service_icon.dart';

final binderyVersionProvider =
    FutureProvider.autoDispose.family<String, Instance>((ref, instance) async {
  final Dio dio = await ref.watch(dioFactoryProvider).create(instance);
  try {
    final response = await dio.get<dynamic>('api/v1/system/status');
    final data = response.data;
    if (data is! Map || data['version'] is! String ||
        (data['version'] as String).isEmpty) {
      throw const FormatException('Invalid Bindery status response');
    }
    return data['version'] as String;
  } finally {
    dio.close(force: true);
  }
});

class BinderyFoundationScreen extends ConsumerWidget {
  const BinderyFoundationScreen({required this.instance, super.key});
  final Instance instance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(binderyVersionProvider(instance));
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: ListTile(
            leading: const ServiceIcon(kind: ServiceKind.bindery),
            title: const Text('Bindery server'),
            subtitle: version.when(
              skipLoadingOnRefresh: false,
              data: (value) => Text('Connected • Version $value'),
              loading: () => const Text('Connecting…'),
              error: (_, __) => const Text('Unable to read server status'),
            ),
            trailing: IconButton(
              tooltip: 'Refresh server status',
              icon: version.isLoading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
              onPressed: version.isLoading
                  ? null
                  : () => ref.invalidate(binderyVersionProvider(instance)),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Library browsing and management are coming in later beta updates.'),
        ),
      ],
    );
  }
}
