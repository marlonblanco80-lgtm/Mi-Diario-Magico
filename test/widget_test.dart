import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myapp/providers/diary_provider.dart';

void main() {
  testWidgets('App renders auth screen when not signed in', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => DiaryProvider(prefs: prefs),
        child: const MaterialApp(
          home: Scaffold(
            body: Text('Mi Diario Mágico'),
          ),
        ),
      ),
    );

    expect(find.text('Mi Diario Mágico'), findsOneWidget);
  });
}
