import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:fishing_competition/core/router/app_router.dart';
import 'package:fishing_competition/core/services/catch_camera_service.dart';
import 'package:fishing_competition/core/theme/app_theme.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_item.dart';
import 'package:fishing_competition/features/catch_box/data/catch_box_providers.dart';
import 'package:fishing_competition/features/catch_box/presentation/widgets/catch_box_button.dart';

CatchBoxItem _item(String id) => CatchBoxItem(
      id: id,
      userId: 'u1',
      kind: CatchKind.personal,
      photoFile: '$id.jpg',
      wallAtCaptureMs: 1,
    );

Future<void> _pump(WidgetTester tester, List<CatchBoxItem> items) async {
  final router = GoRouter(routes: [
    GoRoute(
      path: '/',
      builder: (_, __) => const Scaffold(body: Center(child: CatchBoxButton())),
    ),
    GoRoute(path: AppRoutes.catchBox, builder: (_, __) => const Text('BOX')),
  ]);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      catchBoxItemsProvider.overrideWith((ref) => Stream.value(items)),
    ],
    child: MaterialApp.router(theme: AppTheme.darkTheme, routerConfig: router),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('보관함이 비어 있으면 "보관함"', (tester) async {
    await _pump(tester, const []);
    expect(find.text('보관함'), findsOneWidget);
  });

  testWidgets('보관함에 사진이 있으면 개수를 함께 보여 준다', (tester) async {
    await _pump(tester, [_item('a'), _item('b'), _item('c')]);
    expect(find.text('보관함 3'), findsOneWidget);
  });

  testWidgets('누르면 보관함 화면으로 간다', (tester) async {
    await _pump(tester, [_item('a')]);
    await tester.tap(find.text('보관함 1'));
    await tester.pumpAndSettle();
    expect(find.text('BOX'), findsOneWidget);
  });
}
