// Build #11 navigation: desktop par permanent navy sidebar (approved
// mockups) — Scan menu mein nahi, Month Report neeche alag, Settings
// corner par. Mobile par 5-item bottom bar (Home/Products/Bill/Khata/
// More). HomeScreen pump nahi hota (Firebase read) — Products tab se
// shell pump hota hai.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:na_traders/main.dart';
import 'package:na_traders/store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pumpShell(WidgetTester tester, AppState st) async {
  await tester.pumpWidget(
    ChangeNotifierProvider<AppState>.value(
      value: st,
      child: const MaterialApp(home: HomeShell()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('desktop: navy sidebar visible, no Scan item, nav switches tabs',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 860);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final st = AppState();
    st.setTab(AppState.tabProducts);
    await _pumpShell(tester, st);

    expect(find.text('Pak Feroza'), findsWidgets); // sidebar title + Admin card
    expect(find.text('Scan'), findsNothing);
    expect(find.text('Gilgit Work'), findsOneWidget);
    expect(find.text('Arif Account'), findsOneWidget);
    expect(find.text('Quotation'), findsOneWidget);
    expect(find.text('Rate List'), findsOneWidget);
    expect(find.byType(BottomNavigationBar), findsNothing);

    await tester.tap(find.text('Bill').first);
    await tester.pumpAndSettle();
    expect(st.tab, AppState.tabBill);

    await tester.tap(find.text('Khata').first);
    await tester.pumpAndSettle();
    expect(st.tab, AppState.tabKhata);
  });

  testWidgets('mobile: 5-item bottom bar, More sheet lists other sections',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final st = AppState();
    st.setTab(AppState.tabProducts);
    await _pumpShell(tester, st);

    // Liquid Glass bottom nav: 5 destinations (labels se check).
    for (final label in ['Home', 'Products', 'Bill', 'Khata', 'More']) {
      expect(find.text(label), findsWidgets, reason: 'bottom nav: $label');
    }

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(find.text('Gilgit Work'), findsOneWidget);
    expect(find.text('Arif Account'), findsOneWidget);

    await tester.tap(find.text('Gilgit Work'));
    await tester.pumpAndSettle();
    expect(st.tab, AppState.tabGilgit);
  });
}
