import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ubaa_app/domain.dart';
import 'package:ubaa_app/src/ui/features/health_cloud/mascot.dart';
import 'package:ubaa_app/src/ui/features/health_cloud/td_exercise.dart';
import 'package:ubaa_app/src/ui/features/health_cloud/view.dart';

const latest = HealthCloudYear(year: 2026, key: '2026-2027_1');
const earlier = HealthCloudYear(year: 2025, key: '2025-2026_1');

HealthCloudPage page(HealthCloudYear year, double weight) => HealthCloudPage(
  years: const [latest, earlier],
  selectedYear: year.key,
  route: ConnectionMode.direct,
  report: HealthCloudReport(
    weightKg: weight,
    events: const [
      HealthCloudEvent(name: '800米跑', result: '4′18″', score: 64),
      HealthCloudEvent(name: '50米跑', result: '8秒', score: 70),
      HealthCloudEvent(name: '立定跳远'),
      HealthCloudEvent(name: '仰卧起坐', result: '0次', score: 0, grade: '不及格'),
    ],
  ),
);

Future<void> mount(WidgetTester tester, ReadHealthCloud read) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: HealthCloudView(read: read)),
      ),
    );

void main() {
  test('运动记录跨北京时间零点重置，学期数保持不变', () {
    final late = DateTime.utc(2026, 12, 25, 15, 59);
    final next = late.add(const Duration(minutes: 1));
    final first = const TdProgress(completed: 10).toggle(TdPeriod.noon, late);
    expect(first.onDay(late), {TdPeriod.noon});
    expect(first.onDay(next), isEmpty);
    final second = first.toggle(TdPeriod.morning, next);
    expect(second.onDay(next), {TdPeriod.morning});
    expect(second.completed, 10);
    expect(second.toggle(TdPeriod.morning, next).onDay(next), isEmpty);
  });

  testWidgets('今日勾选独立保存，重新进入可撤销', (tester) async {
    var data = const TdProgress(completed: 2);
    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(
          home: TdExercisePage(
            key: UniqueKey(),
            access: TdExerciseAccess(
              read: () async => data,
              save: (value) async => data = value,
              openUrl: (_) async => true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('早上'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
    }

    await open();
    await tester.tap(find.text('早上'));
    await tester.pumpAndSettle();
    expect(data.periods, {TdPeriod.morning});
    await open();
    expect(find.text('今日已记录 1 个时段'), findsOneWidget);
    await tester.tap(find.text('早上'));
    await tester.pumpAndSettle();
    expect(data.periods, isEmpty);
    expect(data.completed, 2);
  });

  testWidgets('校方 HTTPS 入口由浏览器打开，校园网地址可复制', (tester) async {
    final platform = tester.binding.defaultBinaryMessenger;
    Object? copied;
    Uri? opened;
    platform.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments;
      return null;
    });
    addTearDown(
      () => platform.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TdExercisePage(
          access: TdExerciseAccess(
            read: () async => null,
            save: (_) async {},
            openUrl: (url) async {
              opened = url;
              return url.isScheme('https');
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final pageScroll = find.byType(Scrollable).first;
    final copy = find.text('复制校园网健康云地址');
    await tester.scrollUntilVisible(copy, 200, scrollable: pageScroll);
    await tester.tap(copy);
    await tester.pumpAndSettle();
    expect(copied, {'text': 'http://10.212.28.38/index.php'});
    expect(opened, isNull);
    final vpn = find.text('北航 VPN');
    await tester.scrollUntilVisible(vpn, 200, scrollable: pageScroll);
    await tester.tap(vpn);
    await tester.pumpAndSettle();
    expect(opened, Uri.https('e.buaa.edu.cn', '/'));
  });

  testWidgets('体测读取失败时仍可记录体锻进度并重新打开', (tester) async {
    var progress = const TdProgress(completed: 3);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HealthCloudView(
            read: (_) async => throw StateError('离线'),
            tdExercise: TdExerciseAccess(
              read: () async => progress,
              save: (value) async => progress = value,
              openUrl: (_) async => true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('体锻（TD）'));
    await tester.pumpAndSettle();
    expect(find.text('3 / 32 次'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '-1');
    await tester.tap(find.text('保存进度'));
    await tester.pumpAndSettle();
    expect(
      (completed: progress.completed, target: progress.target),
      (completed: 3, target: 32),
    );
    await tester.enterText(find.byType(TextFormField).first, '5');
    await tester.tap(find.text('保存进度'));
    await tester.pumpAndSettle();
    expect(
      (completed: progress.completed, target: progress.target),
      (completed: 5, target: 32),
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('体锻（TD）'));
    await tester.pumpAndSettle();
    expect(find.text('5 / 32 次'), findsOneWidget);
  });

  testWidgets('体重的任意一端都能围绕中心对称伸缩', (tester) async {
    await mount(tester, (_) async => page(latest, 68));
    await tester.pumpAndSettle();
    final weight = find.byType(RangeSlider).first;
    final mascot = find.byType(HealthCloudMascot);
    final originalWidth = tester.widget<HealthCloudMascot>(mascot).widthScale;
    final initial = tester.widget<RangeSlider>(weight);
    initial.onChanged!(
      RangeValues(initial.values.start - .08, initial.values.end),
    );
    await tester.pump();
    final wider = tester.widget<RangeSlider>(weight);
    expect(wider.values.start + wider.values.end, closeTo(1, .0001));
    expect(wider.values.end, greaterThan(initial.values.end));
    expect(
      tester.widget<HealthCloudMascot>(mascot).widthScale,
      greaterThan(originalWidth),
    );

    wider.onChanged!(RangeValues(wider.values.start, wider.values.end - .11));
    await tester.pump();
    final narrower = tester.widget<RangeSlider>(weight);
    expect(narrower.values.start + narrower.values.end, closeTo(1, .0001));
    expect(narrower.values.end, lessThan(initial.values.end));
  });

  testWidgets('切换类别和刷新重新读取，临时滑杆值不会覆盖成绩', (tester) async {
    final calls = <String?>[];
    await mount(tester, (year) async {
      calls.add(year);
      return page(latest, 68);
    });
    await tester.pumpAndSettle();
    final weight = find.byType(RangeSlider).first;
    expect(find.text('体重 · 68 kg'), findsOneWidget);
    final slider = tester.widget<RangeSlider>(weight);
    slider.onChanged!(
      RangeValues(slider.values.start - .04, slider.values.end),
    );
    await tester.pump();
    expect(find.text('体重 · 68 kg'), findsNothing);

    await tester.tap(find.byTooltip('运动成绩'));
    await tester.pumpAndSettle();
    expect(find.text('800米跑'), findsOneWidget);
    expect(find.text('4′18″'), findsOneWidget);
    expect(find.text('缺'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('0次'), findsOneWidget);
    final longTitle = tester.getTopLeft(find.text('800米跑'));
    final longScore = tester.getTopLeft(find.text('64'));
    expect(longScore.dx, greaterThan(longTitle.dx));
    expect(longScore.dy, lessThan(tester.getTopLeft(find.text('4′18″')).dy));
    await tester.tap(find.byTooltip('身体指标'));
    await tester.pumpAndSettle();
    expect(find.text('体重 · 68 kg'), findsOneWidget);
    await tester.tap(find.byTooltip('刷新体测成绩'));
    await tester.pumpAndSettle();
    expect(calls, [null, latest.key, latest.key, latest.key]);
  });

  testWidgets('连续选年份时不接受迟到的成绩', (tester) async {
    final yearRequest = Completer<HealthCloudPage>();
    await mount(tester, (year) {
      return switch (year) {
        null => Future.value(page(latest, 68)),
        '2026-2027_1' => Future.value(page(latest, 69)),
        _ => yearRequest.future,
      };
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025'));
    await tester.pump();
    await tester.tap(find.text('2026'));
    await tester.pumpAndSettle();
    yearRequest.complete(page(earlier, 81));
    await tester.pumpAndSettle();
    expect(find.text('体重 · 69 kg'), findsOneWidget);
    expect(find.text('体重 · 81 kg'), findsNothing);
  });
}
