import 'package:core_models/core_models.dart';
import 'package:core_router/core_router.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../bindery/library_api.dart';
import 'bindery_library_screen.dart';
import 'bindery_discovery_screen.dart';

/// Only implemented destinations are registered. Future milestones extend
/// this list with Activity, Calendar, Discover and Settings.
class BinderyHome extends StatefulWidget {
  const BinderyHome({required this.instance, required this.drawer, super.key});
  final Instance instance;
  final Widget drawer;

  @override
  State<BinderyHome> createState() => _BinderyHomeState();
}

class _BinderyHomeState extends State<BinderyHome> {
  final _scaffold = GlobalKey<ScaffoldState>();
  int _selected = 0;
  BinderyCollection _discoverKind = BinderyCollection.author;
  int _discoverGeneration = 0;
  int _libraryRevision = 0;

  @override
  Widget build(BuildContext context) {
    final destinations = <({NavigationDestination navigation, Widget body})>[
      (
        navigation: const NavigationDestination(
          icon: Icon(Icons.library_books_outlined),
          selectedIcon: Icon(Icons.library_books),
          label: 'Library',
        ),
        body: BinderyLibraryScreen(key: ValueKey(widget.instance.id), instance: widget.instance, revision: _libraryRevision, onDrawer: () => _scaffold.currentState?.openDrawer(), onAdd: (kind) => setState(() { _discoverKind = kind; _discoverGeneration++; _selected = 1; })),
      ),
      (
        navigation: const NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
        body: BinderyDiscoveryScreen(key: ValueKey(_discoverGeneration), instance: widget.instance, initialKind: _discoverKind, onAdded: () => setState(() => _libraryRevision++)),
      ),
    ];
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (_scaffold.currentState?.isDrawerOpen ?? false) {
          _scaffold.currentState!.closeDrawer();
        } else if (_selected != 0) {
          setState(() => _selected = 0);
        } else {
          context.goNamed(AtriumRoutes.dashboardName);
        }
      },
      child: Scaffold(
        key: _scaffold,
        drawer: widget.drawer,
        drawerEdgeDragWidth: 32,
        appBar: _selected == 1 ? AppBar(title: const Text('Discover')) : null,
        body: IndexedStack(index: _selected, children: destinations.map((d) => d.body).toList()),
        bottomNavigationBar: destinations.length < 2 ? null : NavigationBar(
          selectedIndex: _selected,
          onDestinationSelected: (index) => setState(() => _selected = index),
          destinations: destinations.map((d) => d.navigation).toList(),
        ),
      ),
    );
  }
}
