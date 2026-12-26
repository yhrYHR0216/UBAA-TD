import 'package:flutter_test/flutter_test.dart';
import 'package:ubaa_app/domain.dart';
import 'package:ubaa_app/platform.dart';
import 'package:ubaa_app/src/host/coordinators/host_stores.dart';

void main() {
  test('账号隔离、一致读写以及本机数据清理', () async {
    final prefs = MemoryPreferenceValues();
    HostStores open() => HostStores.resolve(
      preferences: prefs,
      usePreferenceValues: true,
      synthetic: true,
    );
    final progress = const TdProgress(
      completed: 18,
    ).toggle(TdPeriod.noon, DateTime.utc(2026, 12, 1, 5));
    await open().tdProgress.write('test-alpha', progress);
    await open().tdProgress.write('test-beta', const TdProgress(completed: 6));
    final read = await open().tdProgress.read('test-alpha');
    expect(read!.completed, 18);
    expect(read.onDay(DateTime.utc(2026, 12, 1, 5)), {TdPeriod.noon});
    await open().tdProgress.clear('test-alpha');
    expect(await open().tdProgress.read('test-alpha'), isNull);
    expect((await open().tdProgress.read('test-beta'))!.completed, 6);
  });
}
