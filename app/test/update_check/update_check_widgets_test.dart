import 'package:atrium/src/update_check/enhanced_release.dart';
import 'package:atrium/src/update_check/update_check_state.dart';
import 'package:atrium/src/update_check/update_check_tile.dart';
import 'package:atrium/src/update_check/update_checker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

class _FixedChecker extends UpdateChecker {
  _FixedChecker(this._fixed) {
    if (_fixed.status == UpdateStatus.updateAvailable) {
      release = const EnhancedRelease(99, 'rmg', 'https://example/apk',
          'https://example/tag', '', '', '', 100);
    }
  }
  @override
  String get branch => 'rmg';
  final UpdateCheckState _fixed;
  @override
  UpdateCheckState build() => _fixed;
  @override
  Future<void> check() async {}
}

Future<void> _pump(WidgetTester tester, UpdateCheckState state, Widget child) {
  return tester.pumpWidget(
    ProviderScope(
      overrides: <Override>[
        updateCheckProvider.overrideWith(() => _FixedChecker(state)),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
}

void main() {
  testWidgets('tile shows Tap to check when idle', (WidgetTester tester) async {
    await _pump(tester, const UpdateCheckState(), const UpdateCheckTile());
    expect(find.text('Check for updates'), findsOneWidget);
    expect(find.text('Tap to check'), findsOneWidget);
    expect(find.text('Update channel'), findsOneWidget);
    expect(find.text('rmg'), findsOneWidget);
    expect(find.text('Download and install'), findsNothing);
  });

  testWidgets('tile shows the available build and install action',
      (WidgetTester tester) async {
    await _pump(
      tester,
      const UpdateCheckState(
        status: UpdateStatus.updateAvailable,
        latestVersion: '99',
        releaseUrl: 'https://example/tag',
      ),
      const UpdateCheckTile(),
    );
    expect(find.text('Build 99 is available'), findsOneWidget);
    expect(find.byIcon(Icons.open_in_new), findsOneWidget);
    expect(find.text('Download and install'), findsOneWidget);
  });
}
