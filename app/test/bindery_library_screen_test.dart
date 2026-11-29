import 'package:core_models/core_models.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/src/bindery/library_api.dart';
import '../lib/src/screens/bindery_home.dart';
import '../lib/src/screens/bindery_library_screen.dart';

void main() {
  testWidgets('Library opens directly, supports grid and collection switching', (tester) async {
    const instance = Instance(id: 'bindery-test', name: 'Test Bindery',
      kind: ServiceKind.bindery, localUrl: 'http://localhost:8787',
      externalUrl: '', urlMode: UrlMode.auto,
      auth: InstanceAuth.apiKey(apiKey: 'test'));
    final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8787/'));
    addTearDown(() => dio.close());
    dio.interceptors.add(InterceptorsWrapper(onRequest: (options, handler) {
      final item = options.path.endsWith('/author')
          ? {'id': 1, 'authorName': 'Test Author'}
          : {'id': 2, 'title': 'Test Book'};
      handler.resolve(Response(requestOptions: options, data: {
        'items': [item], 'total': 1, 'offset': 0, 'limit': 40,
      }));
    }));
    await tester.pumpWidget(ProviderScope(
      overrides: [binderyLibraryApiProvider(instance).overrideWith((ref) async => BinderyLibraryApi(dio))],
      child: const MaterialApp(home: BinderyHome(instance: instance, drawer: Drawer())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Test Author'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.byTooltip('Switch to grid view'));
    await tester.pumpAndSettle();
    expect(find.byType(SliverGrid), findsOneWidget);
    await tester.tap(find.text('Books'));
    await tester.pumpAndSettle();
    expect(find.text('Test Book'), findsOneWidget);
    expect(find.text('Test Author'), findsNothing);
    expect(find.text('1 books'), findsOneWidget);
    await tester.tap(find.text('Add Book'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SearchBar, 'Search books...'), findsOneWidget);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(find.text('Test Book'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
