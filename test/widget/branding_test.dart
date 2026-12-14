import 'package:arvion/core/branding/brand_logo.dart';
import 'package:arvion/core/theme/app_theme.dart';
import 'package:arvion/shared/widgets/data_table.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

String assetOf(WidgetTester tester) {
  final Image image = tester.widget<Image>(find.byType(Image));
  final ImageProvider provider = image.image;
  expect(provider, isA<AssetImage>());
  return (provider as AssetImage).assetName;
}

void main() {
  testWidgets('light theme shows the approved light-mode symbol',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: const Scaffold(body: Center(child: BrandMark(height: 40))),
      ),
    );
    expect(assetOf(tester), BrandAssets.symbolLight);
  });

  testWidgets('dark theme shows the approved dark-mode symbol',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: const Scaffold(body: Center(child: BrandMark(height: 40))),
      ),
    );
    expect(assetOf(tester), BrandAssets.symbolDark);
  });

  testWidgets('switching brightness swaps the logo without a restart',
      (WidgetTester tester) async {
    Widget app(ThemeMode mode) => MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: mode,
          home: const Scaffold(body: Center(child: BrandLogo(height: 36))),
        );

    await tester.pumpWidget(app(ThemeMode.light));
    expect(assetOf(tester), BrandAssets.symbolLight);
    expect(find.text('ARVION'), findsOneWidget);

    await tester.pumpWidget(app(ThemeMode.dark));
    await tester.pumpAndSettle();
    expect(assetOf(tester), BrandAssets.symbolDark);
  });

  testWidgets('tables render as cards on a phone-width viewport',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: DataTableView<Map<String, String>>(
            rows: const <Map<String, String>>[
              <String, String>{'name': 'Rahim', 'phone': '017'},
            ],
            mobileTitle: (Map<String, String> row) => row['name']!,
            mobileSubtitle: (Map<String, String> row) => row['phone']!,
            columns: <TableColumnSpec<Map<String, String>>>[
              TableColumnSpec<Map<String, String>>(
                label: 'Name',
                cell: (BuildContext context, Map<String, String> row) =>
                    Text(row['name']!),
              ),
              TableColumnSpec<Map<String, String>>(
                label: 'Phone',
                cell: (BuildContext context, Map<String, String> row) =>
                    Text(row['phone']!),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Rahim'), findsOneWidget);
    expect(find.text('NAME'), findsNothing, reason: 'card layout has no header');
  });

  testWidgets('tables render a header row on a desktop viewport',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: DataTableView<Map<String, String>>(
            rows: const <Map<String, String>>[
              <String, String>{'name': 'Rahim', 'phone': '017'},
            ],
            columns: <TableColumnSpec<Map<String, String>>>[
              TableColumnSpec<Map<String, String>>(
                label: 'Name',
                cell: (BuildContext context, Map<String, String> row) =>
                    Text(row['name']!),
              ),
              TableColumnSpec<Map<String, String>>(
                label: 'Phone',
                cell: (BuildContext context, Map<String, String> row) =>
                    Text(row['phone']!),
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('NAME'), findsOneWidget);
    expect(find.text('Rahim'), findsOneWidget);
  });
}
