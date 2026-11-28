import 'dart:async';
import 'dart:typed_data';
import 'package:core_models/core_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bindery/discovery_api.dart';
import '../bindery/library_api.dart';
import 'bindery_library_screen.dart';

final _discoveryCover = FutureProvider.autoDispose.family<Uint8List?, (Instance, String)>((ref, args) async {
  final api = await ref.watch(binderyLibraryApiProvider(args.$1).future);
  return api.cover(args.$2);
});

class _ResultCover extends ConsumerWidget {
  const _ResultCover(this.instance, this.result);
  final Instance instance;
  final BinderyDiscoveryResult result;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fallback = Icon(result.kind == BinderyCollection.author ? Icons.person_outline : Icons.menu_book_outlined);
    final bytes = result.image.isEmpty ? null : ref.watch(_discoveryCover((instance, result.image))).value;
    return SizedBox(width: 100, height: 150, child: bytes == null ? fallback :
      Image.memory(bytes, fit: BoxFit.contain, errorBuilder: (_, __, ___) => fallback));
  }
}

class BinderyDiscoveryScreen extends ConsumerStatefulWidget {
  const BinderyDiscoveryScreen({required this.instance, this.initialKind = BinderyCollection.author, this.onAdded, this.onDrawer, super.key});
  final Instance instance;
  final BinderyCollection initialKind;
  final VoidCallback? onAdded;
  final VoidCallback? onDrawer;
  @override
  ConsumerState<BinderyDiscoveryScreen> createState() => _BinderyDiscoveryScreenState();
}

class _BinderyDiscoveryScreenState extends ConsumerState<BinderyDiscoveryScreen> {
  final _query = TextEditingController();
  Timer? _debounce;
  void _changed(String value) {
    _debounce?.cancel();
    ++_generation;
    setState(() { _results = []; _busy = false; _searched = false; _failed = false; });
    if (value.trim().isNotEmpty) _debounce = Timer(const Duration(milliseconds: 600), () { if (mounted) _search(); });
  }
  late BinderyCollection _kind = widget.initialKind;
  List<BinderyDiscoveryResult> _results = [];
  bool _busy = false, _searched = false, _failed = false;
  int _generation = 0;
  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }
  Future<BinderyDiscoveryApi> _api() async =>
      BinderyDiscoveryApi((await ref.read(binderyLibraryApiProvider(widget.instance).future)).dio);
  Future<void> _search() async {
    final term = _query.text.trim();
    if (term.isEmpty) return;
    final generation = ++_generation;
    final kind = _kind;
    setState(() { _busy = true; _failed = false; _searched = true; _results = []; });
    try {
      final rows = await (await _api()).search(kind, term);
      if (!mounted || generation != _generation) return;
      setState(() { _results = rows; _busy = false; });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() { _failed = true; _busy = false; });
    }
  }
  Future<void> _select(BinderyDiscoveryResult result) async {
    final api = await _api();
    if (!mounted) return;
    if (result.libraryId != null) {
      final item = await BinderyLibraryApi(api.dio).detail(result.kind, result.libraryId!);
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
        builder: (_) => BinderyDetailScreen(instance: widget.instance, item: item)));
      return;
    }
    final added = await showModalBottomSheet<String>(context: context, useRootNavigator: true, isScrollControlled: true, useSafeArea: true, isDismissible: false, enableDrag: false, builder: (_) =>
      _AddDialog(api: api, result: result));
    if (added != null && mounted) {
      widget.onAdded?.call();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added)));
      await _search();
    }
  }
  @override
  Widget build(BuildContext context) {
    ref.watch(binderyLibraryApiProvider(widget.instance));
    return Scaffold(appBar: AppBar(leading: IconButton(icon: const Icon(Icons.menu), tooltip: 'Open navigation menu', onPressed: widget.onDrawer), title: SearchBar(
      controller: _query, hintText: 'Search ${_kind.label.toLowerCase()}...',
      elevation: const WidgetStatePropertyAll<double>(0),
      backgroundColor: WidgetStatePropertyAll<Color>(Theme.of(context).colorScheme.surfaceContainerHigh),
      textInputAction: TextInputAction.search, onChanged: _changed,
      onSubmitted: (_) { _debounce?.cancel(); _search(); },
      trailing: [if (_query.text.isNotEmpty) IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close), onPressed: () { _query.clear(); _changed(''); })],
    )), body: Column(children: [
      Padding(padding: const EdgeInsets.all(8), child: SegmentedButton<BinderyCollection>(
        segments: const [
          ButtonSegment(value: BinderyCollection.author, label: Text('Authors')),
          ButtonSegment(value: BinderyCollection.book, label: Text('Books')),
          ButtonSegment(value: BinderyCollection.series, label: Text('Series')),
        ],
        showSelectedIcon: false, expandedInsets: EdgeInsets.zero,
        selected: {_kind}, onSelectionChanged: (values) {
          _debounce?.cancel();
          _query.clear();
          ++_generation;
          setState(() { _kind = values.first; _results = []; _busy = false; _searched = false; _failed = false; });
        })),
      if (_query.text.trim().isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Search metadata to add to your library.')),
      if (_busy) const LinearProgressIndicator(),
      if (_failed) TextButton(onPressed: _search, child: const Text('Search failed. Retry')),
      if (_searched && !_busy && !_failed && _results.isEmpty) const Text('No results'),
      Expanded(child: ListView.builder(itemCount: _results.length, itemBuilder: (context, index) {
        final result = _results[index];
        final author = result.data['author'];
        final subtitle = [
          if (author is Map && author['authorName'] is String) author['authorName'],
          if (result.data['authorName'] is String && result.kind == BinderyCollection.series) result.data['authorName'],
          if (result.data['releaseDate'] is String) (result.data['releaseDate'] as String).split('T').first,
          if (result.data['bookCount'] is int) "${result.data['bookCount']} books",
          if (result.libraryId != null) 'In library',
        ].join(' • ');
        final theme = Theme.of(context);
        final statistics = result.data['statistics'];
        final works = statistics is Map ? statistics['bookCount'] : null;
        final metadata = [
          if (subtitle.isNotEmpty) subtitle,
          if (works is int) 'Up to $works works',
          if (result.data['topWork'] is String) result.data['topWork'] as String,
          if (result.data['provider'] is String) result.data['provider'] as String,
        ].join(' • ');
        return Card(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          clipBehavior: Clip.antiAlias,
          color: theme.colorScheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: InkWell(
            onTap: () async {
              FocusScope.of(context).unfocus();
              try { await _select(result); } catch (_) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open result.')));
              }
            },
            child: Row(children: [
              SizedBox(width: 100, height: 150, child: _ResultCover(widget.instance, result)),
              Expanded(child: Padding(padding: const EdgeInsets.all(16), child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(result.title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (metadata.isNotEmpty) Text(metadata, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: result.libraryId == null
                    ? Icon(Icons.add_circle_outline, color: theme.colorScheme.primary)
                    : Chip(avatar: const Icon(Icons.check, size: 16), label: const Text('Added'))),
                ],
              ))),
            ]),
          ),
        );
      })),
    ]));
  }
}

class _AddDialog extends StatefulWidget {
  const _AddDialog({required this.api, required this.result});
  final BinderyDiscoveryApi api;
  final BinderyDiscoveryResult result;
  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  String _format = '', _monitor = '', _newItems = '';
  bool _searchOnAdd = false, _busy = false;
  String? _error;
  bool _loadingOptions = false, _optionsFailed = false;
  final _latest = TextEditingController(text: '1');
  final Map<String, Map<String, String>> _options = {};
  final Map<String, String> _selected = {};
  final Map<String, String> _defaults = {};
  @override
  void initState() {
    super.initState();
    if (widget.result.kind == BinderyCollection.author) _loadOptions();
  }
  @override
  void dispose() {
    _latest.dispose();
    super.dispose();
  }
  Future<void> _loadOptions() async {
    setState(() { _loadingOptions = true; _optionsFailed = false; });
    try {
      final resources = ['metadataprofile', 'qualityprofile', 'rootfolder'];
      final lists = await Future.wait(resources.map(widget.api.profiles));
      final keys = ['default.media_type', 'author.default_monitor_mode', 'author.default_monitor_latest_count', 'author.default_monitor_new_items', 'library.defaultRootFolderId', 'library.defaultAudiobookRootFolderId', 'author.default_quality_profile_id'];
      final defaults = await Future.wait(keys.map((key) async { try { return await widget.api.setting(key); } catch (_) { return null; } }));
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < resources.length; i++) {
          _options[resources[i]] = {
            '': 'Server default',
            if (resources[i] == 'qualityprofile') 'none': 'None',
            for (final row in lists[i])
              if (row['id'] is int) row['id'].toString(): (row['name'] ?? row['path'] ?? row['id']).toString(),
          };
        }
        for (var i = 0; i < keys.length; i++) {
          if (defaults[i] != null) _defaults[keys[i]] = defaults[i]!;
        }
        final latest = int.tryParse(_defaults['author.default_monitor_latest_count'] ?? '');
        if (latest != null && latest > 0) _latest.text = latest.toString();
        _loadingOptions = false;
      });
    } catch (_) {
      if (mounted) setState(() { _loadingOptions = false; _optionsFailed = true; });
    }
  }
  String _defaultLabel(String key, Map<String, String> labels) {
    final value = labels[_defaults[key]];
    return value == null ? 'Server default' : 'Default: $value';
  }
  int? _id(String key) => int.tryParse(_selected[key] ?? '');
  Widget _profile(String label, String key, String resource) {
    final options = Map<String, String>.of(_options[resource] ?? {'': 'Server default'});
    final setting = switch (key) {
      'root' => 'library.defaultRootFolderId',
      'audioRoot' => 'library.defaultAudiobookRootFolderId',
      'quality' => 'author.default_quality_profile_id',
      _ => '',
    };
    options[''] = _defaultLabel(setting, options);
    return _choice(label, _selected[key] ?? '', options, (v) => _selected[key] = v);
  }

  Future<void> _add() async {
    if (_monitor == 'latest' && (int.tryParse(_latest.text) ?? 0) < 1) {
      setState(() => _error = 'Enter a positive number of books.');
      return;
    }
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      if (widget.result.kind == BinderyCollection.series) {
        await widget.api.addSeries(widget.result);
      } else if (widget.result.kind == BinderyCollection.author) {
        await widget.api.addAuthor(widget.result.authorRequest(searchOnAdd: _searchOnAdd,
          mediaType: _format.isEmpty ? null : _format,
          monitorMode: _monitor.isEmpty ? null : _monitor,
          monitorNewItems: _newItems.isEmpty ? null : _newItems,
          monitorLatestCount: _monitor == 'latest' ? int.tryParse(_latest.text) : null,
          metadataProfileId: _id('metadata'), rootFolderId: _id('root'),
          audiobookRootFolderId: _format == 'ebook' ? null : _id('audioRoot'),
          qualityProfileId: _id('quality'), qualityProfileChanged: (_selected['quality'] ?? '').isNotEmpty));
      } else {
        await widget.api.addBook(widget.result, mediaType: _format, searchOnAdd: _searchOnAdd);
      }
      if (mounted) Navigator.of(context).pop('Added to library. Server processing may continue.');
    } on DioException catch (error) {
      if (!mounted) return;
      final data = error.response?.data;
      if (error.response?.statusCode == 409 && data is Map && data['formatWidened'] == true) {
        Navigator.of(context).pop('Existing book formats expanded.');
        return;
      }
      setState(() {
        _busy = false;
        _error = error.response?.statusCode == 409
          ? (data is Map && data['formatWidened'] == true ? 'Already in library; formats were expanded.' : 'Already in library.')
          : 'Unable to add. Check server settings and library before retrying.';
      });
    } catch (_) {
      if (mounted) setState(() { _busy = false; _error = 'Unable to confirm addition. Check library before retrying.'; });
    }
  }
  Widget _choice(String label, String value, Map<String, String> options, ValueChanged<String> change) =>
    DropdownButtonFormField<String>(isExpanded: true, initialValue: value, decoration: InputDecoration(labelText: label),
      items: options.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
      onChanged: _busy ? null : (v) { if (v != null) setState(() => change(v)); });
  @override
  Widget build(BuildContext context) => PopScope(canPop: !_busy, child: SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(24, 24, 24, 16 + MediaQuery.viewInsetsOf(context).bottom), child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Add ${widget.result.title}', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 16),
      if (widget.result.kind == BinderyCollection.series) const Text('Create a Hardcover-linked series. Books are not added automatically.'),
      if (widget.result.kind != BinderyCollection.series) _choice('Format', _format, {'': _defaultLabel('default.media_type', {'ebook': 'Ebook', 'audiobook': 'Audiobook', 'both': 'Both'}), 'ebook': 'Ebook', 'audiobook': 'Audiobook', 'both': 'Both'}, (v) => _format = v),
      if (widget.result.kind == BinderyCollection.author) ...[
        _choice('Monitor existing books', _monitor, {'': _defaultLabel('author.default_monitor_mode', {'all': 'All', 'future': 'Future', 'latest': 'Latest', 'none': 'None'}), 'all': 'All', 'future': 'Future', 'latest': 'Latest', 'none': 'None'}, (v) => _monitor = v),
        _choice('Newly discovered books', _newItems, {'': _defaultLabel('author.default_monitor_new_items', {'all': 'Follow monitor mode', 'none': 'Do not add'}), 'all': 'Follow monitor mode', 'none': 'Do not add'}, (v) => _newItems = v),
        if (_monitor == 'latest') TextField(controller: _latest, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Latest book count')),
        if (_loadingOptions) const LinearProgressIndicator(),
        if (_optionsFailed) TextButton(onPressed: _loadOptions, child: const Text('Profile options unavailable. Retry')),
        if (!_loadingOptions && !_optionsFailed) ...[
          _profile('Metadata profile', 'metadata', 'metadataprofile'),
          _profile('Quality profile', 'quality', 'qualityprofile'),
          _profile('Root folder', 'root', 'rootfolder'),
          if (_format != 'ebook') _profile('Audiobook root folder', 'audioRoot', 'rootfolder'),
        ],
        const Text('Adding an author starts a catalogue sync. Server defaults may monitor many books.'),
      ],
      if (widget.result.kind != BinderyCollection.series) CheckboxListTile(value: _searchOnAdd, onChanged: _busy ? null : (v) => setState(() => _searchOnAdd = v ?? false), title: const Text('Search on add')),
      if (_error != null) Text(_error!),
      if (_busy) const LinearProgressIndicator(),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      TextButton(onPressed: _busy ? null : () => Navigator.of(context).pop(), child: const Text('Cancel')),
      FilledButton(onPressed: _busy || _loadingOptions ? null : _add, child: const Text('Add')),
      ]),
    ])))));
}
