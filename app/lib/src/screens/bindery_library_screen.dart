import 'dart:async';
import 'dart:typed_data';

import 'package:core_models/core_models.dart';
import 'package:core_ui/core_ui.dart';
import 'package:core_networking/core_networking.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bindery/library_api.dart';
import '../bindery/management_api.dart';
import 'bindery_foundation_screen.dart';

final binderyLibraryApiProvider = FutureProvider.autoDispose.family<BinderyLibraryApi, Instance>((ref, instance) async {
  final dio = await ref.watch(dioFactoryProvider).create(instance);
  ref.onDispose(() => dio.close(force: true));
  return BinderyLibraryApi(dio);
});

final _coverProvider = FutureProvider.autoDispose.family<Uint8List?, (Instance, String)>((ref, args) async {
  final api = await ref.watch(binderyLibraryApiProvider(args.$1).future);
  return api.cover(args.$2);
});

class _Cover extends ConsumerWidget {
  const _Cover(this.instance, this.item, {this.width = 48});
  final Instance instance;
  final BinderyItem item;
  final double width;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final placeholder = Icon(item.kind == BinderyCollection.author ? Icons.person_outline : Icons.menu_book_outlined);
    final bytes = item.image.isEmpty ? null : ref.watch(_coverProvider((instance, item.image))).value;
    return SizedBox(width: width, height: width * 1.45, child: bytes == null
      ? placeholder : Image.memory(bytes, cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).ceil(), fit: BoxFit.contain, errorBuilder: (context, error, stack) => placeholder));
  }
}

class BinderyLibraryScreen extends ConsumerStatefulWidget {
  const BinderyLibraryScreen({required this.instance, this.onAdd, this.onDrawer, this.revision = 0, super.key});
  final Instance instance;
  final ValueChanged<BinderyCollection>? onAdd;
  final VoidCallback? onDrawer;
  final int revision;
  @override
  ConsumerState<BinderyLibraryScreen> createState() => _BinderyLibraryScreenState();
}

class _BinderyLibraryScreenState extends ConsumerState<BinderyLibraryScreen> {
  BinderyCollection _kind = BinderyCollection.author;
  final _search = TextEditingController();
  Timer? _searchDebounce;
  void _searchChanged(String value) {
    ++_generation;
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 600), () { if (mounted) _load(reset: true); });
  }
  String _status = '', _media = '', _monitored = '';
  int _generation = 0;
  int _offset = 0;
  int? _total;
  String _appliedSearch = '';
  bool _grid = false;
  bool _busy = true, _more = false, _failed = false;
  List<BinderyItem> _items = [];
  @override
  void initState() {
    super.initState();
    Future.microtask(() { if (mounted) _load(reset: true); });
  }
  @override
  void didUpdateWidget(covariant BinderyLibraryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) Future.microtask(() { if (mounted) _load(reset: true); });
  }
  @override
  void dispose() {
    _searchDebounce?.cancel();
    _search.dispose();
    super.dispose();
  }
  Future<void> _load({bool reset = false}) async {
    if (!reset && _busy) return;
    if (reset) _searchDebounce?.cancel();
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _failed = false;
      if (reset) { _items = []; _offset = 0; _more = false; _total = null; }
    });
    final kind = _kind;
    final offset = _offset;
    if (reset) _appliedSearch = _search.text.trim();
    final search = _appliedSearch;
    final status = _status, media = _media, monitored = _monitored;
    try {
      final api = await ref.read(binderyLibraryApiProvider(widget.instance).future);
      final page = kind == BinderyCollection.book && status == 'missing'
        ? await BinderyManagementApi(api.dio).wanted(offset: offset, search: search)
        : await api.list(kind, offset: offset, search: search, status: status, mediaType: media, monitored: monitored);
      if (!mounted || generation != _generation) return;
      setState(() {
        final ids = _items.map((item) => item.id).toSet();
        _items.addAll(page.items.where((item) => ids.add(item.id)));
        _offset = page.nextOffset;
        _total = page.total;
        _more = page.hasMore;
        _busy = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() { _busy = false; _failed = true; });
    }
  }
  Widget _filter(String label, String value, Map<String, String> choices, ValueChanged<String> change) =>
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final entry in choices.entries)
          ChoiceChip(label: Text(entry.value), selected: value == entry.key,
            onSelected: (selected) { if (selected) { setState(() => change(entry.key)); _load(reset: true); } }),
      ]),
      const SizedBox(height: 20),
    ]);
  Future<void> _showFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, update) {
            return SafeArea(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_kind == BinderyCollection.book) ...[
                        _filter('Availability', _status, {'': 'All statuses', 'imported': 'In library', 'wanted': 'Wanted', 'missing': 'Wanted / missing', 'skipped': 'Skipped'}, (v) { _status = v; if (v == 'missing') { _media = ''; _monitored = ''; } update(() {}); }),
                        if (_status != 'missing') _filter('Format', _media, {'': 'All formats', 'ebook': 'Ebook', 'audiobook': 'Audiobook'}, (v) { _media = v; update(() {}); }),
                      ],
                      if (_status != 'missing') _filter('Monitoring', _monitored, {'': 'All monitoring', 'true': 'Monitored', 'false': 'Unmonitored'}, (v) { _monitored = v; update(() {}); }),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Keep the authenticated client alive while the library route is visible.
    ref.watch(binderyLibraryApiProvider(widget.instance));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.menu), tooltip: 'Open navigation menu', onPressed: widget.onDrawer),
        title: _kind == BinderyCollection.series ? const Text('Series') : SearchBar(
          controller: _search, hintText: 'Search ${_kind.label.toLowerCase()}',
          textInputAction: TextInputAction.search,
          elevation: const WidgetStatePropertyAll<double>(0),
          backgroundColor: WidgetStatePropertyAll<Color>(theme.colorScheme.surfaceContainerHigh),
          onChanged: _searchChanged,
          onSubmitted: (_) { _searchDebounce?.cancel(); _load(reset: true); },
          trailing: [
            if (_search.text.isNotEmpty) IconButton(tooltip: 'Clear search', icon: const Icon(Icons.close), onPressed: () { _searchDebounce?.cancel(); _search.clear(); _load(reset: true); }),
          ],
        ),
        actions: [
          IconButton(tooltip: _grid ? 'Switch to list view' : 'Switch to grid view', icon: Icon(_grid ? Icons.view_list : Icons.grid_view), onPressed: () => setState(() => _grid = !_grid)),
          IconButton(tooltip: 'Server status', icon: const Icon(Icons.info_outline), onPressed: () => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (_) => SizedBox(height: 220, child: BinderyFoundationScreen(instance: widget.instance)))),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (_kind != BinderyCollection.series) FloatingActionButton.small(heroTag: 'bindery_filters', tooltip: 'Filters',
            backgroundColor: theme.colorScheme.secondaryContainer,
            foregroundColor: theme.colorScheme.onSecondaryContainer,
            onPressed: _showFilters,
            child: const Icon(Icons.tune)),
          const SizedBox(height: 12),
          FloatingActionButton.extended(heroTag: 'bindery_add', shape: const StadiumBorder(),
            backgroundColor: theme.colorScheme.primaryContainer, foregroundColor: theme.colorScheme.onPrimaryContainer,
            onPressed: () => widget.onAdd?.call(_kind), icon: const Icon(Icons.add),
            label: Text(_kind == BinderyCollection.author ? 'Add Author' : _kind == BinderyCollection.book ? 'Add Book' : 'Add Series')),
        ],
      ),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: SegmentedButton<BinderyCollection>(
          segments: BinderyCollection.values.map((kind) => ButtonSegment(value: kind, label: Text(kind.label))).toList(),
          showSelectedIcon: false, expandedInsets: EdgeInsets.zero,
          selected: {_kind}, onSelectionChanged: (values) {
            _searchDebounce?.cancel();
            setState(() { _kind = values.first; _search.clear(); _status = ''; _media = ''; _monitored = ''; });
            _load(reset: true);
          })),
        if (_total != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4), child: Align(alignment: Alignment.centerLeft,
          child: Text('$_total ${_kind.label.toLowerCase()}${_appliedSearch.isNotEmpty || _status.isNotEmpty || _media.isNotEmpty || _monitored.isNotEmpty ? ' matching' : ''}'))),
        Expanded(child: RefreshIndicator(onRefresh: () => _load(reset: true), child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            if (_grid)
              SliverPadding(padding: const EdgeInsets.all(12), sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 160, childAspectRatio: 0.52, mainAxisSpacing: 8, crossAxisSpacing: 8),
                delegate: SliverChildBuilderDelegate((context, index) => _GridItem(instance: widget.instance, item: _items[index], onReturn: () { if (mounted) _load(reset: true); }), childCount: _items.length),
              ))
            else
              SliverList(delegate: SliverChildBuilderDelegate((context, index) => _ItemTile(instance: widget.instance, item: _items[index], onReturn: () { if (mounted) _load(reset: true); }), childCount: _items.length)),
            SliverToBoxAdapter(child: Column(children: [
              if (_busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
              if (_failed) Center(child: TextButton(onPressed: () => _load(reset: _items.isEmpty), child: const Text('Unable to load library. Retry'))),
              if (!_busy && !_failed && _items.isEmpty) const Padding(padding: EdgeInsets.all(24), child: EmptyView(icon: Icons.menu_book_outlined, title: 'No results', message: 'Try adjusting your search or filters.')),
              if (!_busy && !_failed && _more) Center(child: TextButton(onPressed: _load, child: const Text('Load more'))),
            ])),
            const SliverToBoxAdapter(child: SizedBox(height: 132)),
          ],
        ))),
      ]),
    );
  }
}

class _GridItem extends StatelessWidget {
  const _GridItem({required this.instance, required this.item, this.onReturn});
  final VoidCallback? onReturn;
  final Instance instance;
  final BinderyItem item;
  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () async { await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
        builder: (_) => BinderyDetailScreen(instance: instance, item: item))); onReturn?.call(); },
      child: Padding(padding: const EdgeInsets.all(8), child: Column(children: [
        Expanded(child: Center(child: _Cover(instance, item, width: 112))),
        SizedBox(height: 44 * MediaQuery.textScalerOf(context).scale(1), child: Center(child: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center))),
        SizedBox(height: 36 * MediaQuery.textScalerOf(context).scale(1), child: Center(child: Text(item.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center))),
      ])),
    ),
  );
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({required this.instance, required this.item, this.onReturn});
  final VoidCallback? onReturn;
  final Instance instance;
  final BinderyItem item;
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    child: ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    leading: _Cover(instance, item),
    title: Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis), subtitle: Text(item.subtitle),
    trailing: const Icon(Icons.chevron_right),
    onTap: () async { await Navigator.of(context, rootNavigator: true).push(MaterialPageRoute<void>(
      builder: (_) => BinderyDetailScreen(instance: instance, item: item))); onReturn?.call(); },
  ));
}

final _detailProvider = FutureProvider.autoDispose.family<BinderyItem, (Instance, BinderyCollection, int)>((ref, args) async {
  final api = await ref.watch(binderyLibraryApiProvider(args.$1).future);
  return api.detail(args.$2, args.$3);
});

final _seriesMissingProvider = FutureProvider.autoDispose.family<int, (Instance, int)>((ref, args) async {
  final api = await ref.watch(binderyLibraryApiProvider(args.$1).future);
  return BinderyManagementApi(api.dio).missingSeriesCount(args.$2);
});

class BinderyDetailScreen extends ConsumerStatefulWidget {
  const BinderyDetailScreen({required this.instance, required this.item, super.key});
  final Instance instance;
  final BinderyItem item;
  @override
  ConsumerState<BinderyDetailScreen> createState() => _BinderyDetailScreenState();
}

class _BinderyDetailScreenState extends ConsumerState<BinderyDetailScreen> {
  Instance get instance => widget.instance;
  BinderyItem get item => widget.item;
  bool _saving = false;
  Future<void> _manage(Future<String> Function(BinderyManagementApi) action) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final api = await ref.read(binderyLibraryApiProvider(instance).future);
      final message = await action(BinderyManagementApi(api.dio));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to confirm operation. Refresh before retrying.')));
    } finally {
      if (mounted) {
        ref.invalidate(_detailProvider((instance, item.kind, item.id)));
        if (item.kind == BinderyCollection.series) ref.invalidate(_seriesMissingProvider((instance, item.id)));
        setState(() => _saving = false);
      }
    }
  }
  Future<void> _fill() async {
    String selectedFormat = 'ebook';
    final format = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Populate series', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const Text('Adds missing catalogue books as wanted and may monitor existing books and start automatic downloads.'),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: selectedFormat,
                  decoration: const InputDecoration(labelText: 'Format'),
                  items: const [
                    DropdownMenuItem(value: 'ebook', child: Text('Ebook')),
                    DropdownMenuItem(value: 'audiobook', child: Text('Audiobook')),
                    DropdownMenuItem(value: 'both', child: Text('Both')),
                  ],
                  onChanged: (value) { if (value != null) update(() => selectedFormat = value); },
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(context, selectedFormat), child: const Text('Populate series')),
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
              ]),
            ),
          ),
        ),
      ),
    );
    if (!mounted || format == null) return;
    await _manage((api) async {
      final result = await api.fillSeries(item.id, format);
      return 'Queued: ${result.queued}; skipped by profile: ${result.skippedByProfile}; split parts skipped: ${result.skippedSplitParts}';
    });
  }
  @override
  Widget build(BuildContext context) {
    final provider = _detailProvider((instance, item.kind, item.id));
    final detail = ref.watch(provider);
    return Scaffold(appBar: AppBar(title: Text(item.title), actions: [
      IconButton(tooltip: 'Refresh details', onPressed: _saving ? null : () { ref.invalidate(provider); if (item.kind == BinderyCollection.series) ref.invalidate(_seriesMissingProvider((instance, item.id))); }, icon: const Icon(Icons.refresh)),
    ]), body: detail.when(
      skipLoadingOnRefresh: false,
      data: (value) => ListView(padding: const EdgeInsets.all(16), children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(8), child: _Cover(instance, value, width: 104)),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value.title, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(value.subtitle, style: Theme.of(context).textTheme.bodyMedium),
          ])),
        ]),
        const SizedBox(height: 16),
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Details', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        if (_saving) const LinearProgressIndicator(),
        if (value.data['monitored'] is bool && value.kind != BinderyCollection.series)
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Monitored'),
            subtitle: value.kind == BinderyCollection.book ? const Text('Enabling may start an automatic search') : null,
            value: value.data['monitored'] == true,
            onChanged: _saving ? null : (enabled) => _manage((api) async {
              await api.setMonitored(value, enabled);
              return 'Monitoring updated';
            })),
        if (value.kind == BinderyCollection.author) ...[
          if (value.data['syncInProgress'] == true) const Text('Metadata synchronization in progress'),
          if (const ['all', 'none'].contains(value.field('monitorNewItems')))
            DropdownButtonFormField<String>(
              initialValue: value.field('monitorNewItems'),
              decoration: const InputDecoration(labelText: 'New books'),
              items: const [DropdownMenuItem(value: 'all', child: Text('Follow monitoring mode')), DropdownMenuItem(value: 'none', child: Text('Do not add new books'))],
              onChanged: _saving ? null : (mode) { if (mode != null) _manage((api) async {
                await api.setMonitorNewItems(value.id, mode);
                return 'New-book preference updated';
              }); }),
          TextButton.icon(onPressed: _saving || value.data['syncInProgress'] == true ? null : () => _manage((api) async {
            await api.refreshAuthor(value.id);
            return 'Metadata refresh started. Refresh details later to see changes.';
          }), icon: const Icon(Icons.refresh), label: const Text('Refresh author metadata')),
        ],
        if (value.kind == BinderyCollection.series) ...[
          Text('${value.books.length} linked books'),
          ref.watch(_seriesMissingProvider((instance, value.id))).when(
            data: (count) => Text('$count missing catalogue books'),
            loading: () => const Text('Checking missing books…'),
            error: (_, __) => const Text('Missing catalogue count unavailable'),
          ),
          TextButton.icon(onPressed: _saving ? null : _fill, icon: const Icon(Icons.playlist_add), label: const Text('Populate series')),
        ],
        if (value.field('releaseDate').isNotEmpty) Text('Released: ${value.field('releaseDate').split('T').first}'),
        if (value.field('language').isNotEmpty) Text('Language: ${value.field('language')}'),
        if (value.field('narrator').isNotEmpty) Text('Narrator: ${value.field('narrator')}'),
        if (value.kind == BinderyCollection.book) ...[
          Text('Ebook: ${value.field('ebookFilePath').isNotEmpty ? 'Available' : 'No tracked ebook path'}'),
          Text('Audiobook: ${value.field('audiobookFilePath').isNotEmpty ? 'Available' : 'No tracked audiobook path'}'),
        ],
        ]))),
        if (value.description.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Description', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(value.description),
        ],
        const SizedBox(height: 16),
        if (value.kind != BinderyCollection.book) ...[
          Text('Books', style: Theme.of(context).textTheme.titleLarge),
          if (value.books.isEmpty) const Text('No linked books'),
          for (final book in value.books) _ItemTile(instance: instance, item: book, onReturn: () { if (mounted) ref.invalidate(provider); }),
        ],
      ]),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => Center(child: TextButton(onPressed: () => ref.invalidate(provider), child: const Text('Unable to load details. Retry'))),
    ));
  }
}
