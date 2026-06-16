// Widget tests for PuzzlePad.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:puzzlepad/screens/home_screen.dart';
import 'package:puzzlepad/services/player_store.dart';
import 'package:puzzlepad/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home screen shows the game catalogue', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = PlayerStore();
    await store.load();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(theme: buildTheme(), home: const HomeScreen()),
      ),
    );
    await tester.pump();

    expect(find.text('PuzzlePad'), findsOneWidget);
    expect(find.text('2048'), findsOneWidget);
    expect(find.text('Memory Match'), findsOneWidget);
    expect(find.text('Sudoku'), findsOneWidget);
  });
}
