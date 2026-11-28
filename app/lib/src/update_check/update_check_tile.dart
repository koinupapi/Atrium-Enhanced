import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../external_links.dart';
import 'enhanced_download.dart';
import 'enhanced_release.dart';
import 'update_check_state.dart';
import 'update_checker.dart';

class UpdateCheckTile extends ConsumerStatefulWidget {
  const UpdateCheckTile({super.key});
  @override
  ConsumerState<UpdateCheckTile> createState() => _UpdateCheckTileState();
}

class _UpdateCheckTileState extends ConsumerState<UpdateCheckTile> {
  CancelToken? token;
  double? progress;
  String? downloaded;
  int? downloadedBuild;
  bool busy = false;

  @override
  void dispose() {
    token?.cancel();
    super.dispose();
  }

  void message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> choose(UpdateChecker checker) async {
    setState(() => busy = true);
    try {
      final branches = await checker.branches();
      if (!mounted) return;
      final chosen = await showDialog<String>(context: context, builder: (context) =>
        SimpleDialog(title: const Text('Update channel'), children: [
          for (final branch in branches)
            SimpleDialogOption(onPressed: () => Navigator.pop(context, branch),
              child: Text(branch == 'rmg' ? 'Stable — rmg' : branch)),
        ]));
      if (chosen != null && mounted) {
        downloaded = null;
        await checker.selectBranch(chosen);
      }
    } catch (error) {
      message(EnhancedReleaseRepository.describeError(error));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> install(EnhancedRelease release) async {
    setState(() { busy = true; progress = null; });
    final cancel = CancelToken();
    token = cancel;
    try {
      if (downloaded == null || downloadedBuild != release.build) {
        downloaded = await EnhancedDownload().download(release, cancel, (received, total) {
          if (mounted) setState(() => progress = total > 0 ? received / total : null);
        });
        downloadedBuild = release.build;
      }
      if (!mounted || cancel.isCancelled) return;
      final launched = await EnhancedDownload.install(downloaded!);
      if (!launched) message('Allow installs from Atrium Enhanced, then tap Install again.');
    } catch (error) {
      downloaded = null;
      if (!cancel.isCancelled) message('Update failed: $error');
    } finally {
      token = null;
      if (mounted) setState(() { busy = false; progress = null; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(updateCheckProvider);
    final checker = ref.read(updateCheckProvider.notifier);
    final checking = state.status == UpdateStatus.checking;
    final release = checker.release;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      ListTile(leading: const Icon(Icons.alt_route), title: const Text('Update channel'),
        subtitle: Text(checker.branch), onTap: busy || checking ? null : () => choose(checker)),
      ListTile(leading: const Icon(Icons.system_update_outlined),
        title: const Text('Check for updates'),
        subtitle: Text(switch (state.status) {
          UpdateStatus.idle => 'Tap to check',
          UpdateStatus.checking => 'Checking...',
          UpdateStatus.upToDate => checker.diagnostic ?? 'Up to date',
          UpdateStatus.updateAvailable => 'Build ${state.latestVersion} is available',
          UpdateStatus.error => checker.diagnostic ?? 'Could not check, tap to retry',
        }),
        trailing: checking ? const SizedBox(width: 18, height: 18,
          child: CircularProgressIndicator(strokeWidth: 2)) : null,
        onTap: busy || checking ? null : () => checker.check()),
      if (checker.installed != null)
        ListTile(title: Text('Installed build #${checker.installed}'),
          subtitle: Text(checker.diagnostic ?? '')),
      if (state.status == UpdateStatus.updateAvailable && release != null) ...[
        ListTile(title: Text(downloadedBuild == release.build && downloaded != null ? 'Install update' : 'Download and install'),
          leading: const Icon(Icons.download), onTap: busy ? null : () => install(release)),
        ListTile(title: const Text('View release on GitHub'), leading: const Icon(Icons.open_in_new),
          onTap: () => openExternal(ScaffoldMessenger.of(context), release.page)),
      ],
      if (token != null) ...[
        LinearProgressIndicator(value: progress),
        TextButton(onPressed: () => token?.cancel(), child: const Text('Cancel download')),
      ],
    ]);
  }
}
