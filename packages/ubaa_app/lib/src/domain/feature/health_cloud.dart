import 'package:ubaa_bindings/ubaa_bindings.dart'
    show HealthCloudEvent, HealthCloudReport, HealthCloudYear;

import '../common/route.dart';

export 'package:ubaa_bindings/ubaa_bindings.dart'
    show HealthCloudEvent, HealthCloudReport, HealthCloudYear;

enum HealthCloudGrade { missing, unknown, pass, fail }

extension HealthCloudEventStatus on HealthCloudEvent {
  HealthCloudGrade get status {
    if (result == null || grade?.contains('缺项') == true) {
      return HealthCloudGrade.missing;
    }
    if (grade == '不及格') return HealthCloudGrade.fail;
    if (grade == '及格' || grade == '良好' || grade == '优秀') {
      return HealthCloudGrade.pass;
    }
    final points = score;
    return points == null
        ? HealthCloudGrade.unknown
        : points < 60
        ? HealthCloudGrade.fail
        : HealthCloudGrade.pass;
  }
}

final class HealthCloudPage {
  const HealthCloudPage({
    required this.years,
    required this.selectedYear,
    required this.report,
    required this.route,
  });
  final List<HealthCloudYear> years;
  final String? selectedYear;
  final HealthCloudReport? report;
  final ConnectionMode route;
}

typedef ReadHealthCloud = Future<HealthCloudPage> Function(String? year);

enum TdPeriod {
  morning('早上', '07:30–10:00'),
  noon('中午', '11:30–14:00'),
  afternoon('下午', '15:30–20:00');

  const TdPeriod(this.label, this.hours);
  final String label;
  final String hours;
}

/// 当日勾选是个人运动记录，学期累计以本人从健康云核对的次数为准。
final class TdProgress {
  const TdProgress({
    this.completed = 0,
    this.target = 32,
    this.date,
    this.periods = const {},
  });

  final int completed;
  final int target;
  final String? date;
  final Set<TdPeriod> periods;

  static DateTime beijing(DateTime instant) =>
      instant.toUtc().add(const Duration(hours: 8));

  static String day(DateTime instant) =>
      beijing(instant).toIso8601String().substring(0, 10);

  Set<TdPeriod> onDay(DateTime instant) =>
      date == day(instant) ? periods : const <TdPeriod>{};

  TdProgress toggle(TdPeriod period, DateTime instant) {
    final checked = {...onDay(instant)};
    if (!checked.remove(period)) checked.add(period);
    return TdProgress(
      completed: completed,
      target: target,
      date: day(instant),
      periods: Set.unmodifiable(checked),
    );
  }
}

final class TdExerciseAccess {
  const TdExerciseAccess({
    required this.read,
    required this.save,
    required this.openUrl,
  });

  final Future<TdProgress?> Function() read;
  final Future<void> Function(TdProgress) save;
  final Future<bool> Function(Uri) openUrl;
}
