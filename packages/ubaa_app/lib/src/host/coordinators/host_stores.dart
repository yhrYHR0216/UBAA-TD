import 'package:ubaa_app/domain.dart';
import 'package:ubaa_app/platform.dart';
import 'package:ubaa_app/ui.dart';

/// 宿主本地持久化存储集合，统一区分合成后端与真实环境存储。
final class HostStores {
  const HostStores({
    required this.owner,
    required this.place,
    required this.campus,
    required this.reminder,
    required this.bykcFilter,
    required this.cgyyDefaults,
    required this.recentFeature,
    required this.tdProgress,
  });

  factory HostStores.resolve({
    required PreferenceValues preferences,
    required bool usePreferenceValues,
    required bool synthetic,
    YgdkReminderStore? reminder,
    BykcCourseFilterStore? bykcFilter,
    CgyyReservationDefaultsStore? cgyyDefaults,
    RecentFeatureStore? recentFeature,
  }) {
    final memoryValues = MemoryPreferenceValues();
    final placeValues = !usePreferenceValues && synthetic
        ? memoryValues
        : preferences;
    final storeValues = synthetic ? memoryValues : null;
    final scope = synthetic ? 'synthetic' : defaultConfigDirectory();
    return HostStores(
      owner: AccountPreferences<String>(
        scope: scope,
        kind: 'account_owner',
        values: preferences,
        decode: (value) => value as String,
        encode: (value) => value,
      ),
      place: PlacePreferenceStore(
        scope: scope,
        allowedKeys: UiPlaceKeys.all,
        values: placeValues,
      ),
      campus: PreferencesCampusPreferenceStore(
        scope: scope,
        values: placeValues,
      ),
      reminder:
          reminder ??
          PreferencesYgdkReminderStore(scope: scope, values: storeValues),
      bykcFilter:
          bykcFilter ??
          PreferencesBykcCourseFilterStore(scope: scope, values: storeValues),
      cgyyDefaults:
          cgyyDefaults ??
          PreferencesCgyyReservationDefaultsStore(
            scope: scope,
            values: storeValues,
          ),
      recentFeature:
          recentFeature ??
          PreferencesRecentFeatureStore(scope: scope, values: storeValues),
      tdProgress: AccountPreferences<TdProgress>(
        scope: scope,
        kind: 'td_progress',
        values: placeValues,
        decode: (value) => switch (value) {
          {'completed': final int completed, 'target': final int target}
              when completed >= 0 &&
                  completed <= 9999 &&
                  target >= 1 &&
                  target <= 9999 =>
            TdProgress(
              completed: completed,
              target: target,
              date: value['date'] as String?,
              periods: Set.unmodifiable([
                for (final name in (value['periods'] as List? ?? const []))
                  TdPeriod.values.byName(name as String),
              ]),
            ),
          _ => throw const FormatException('无效体锻进度'),
        },
        encode: (value) => {
          'completed': value.completed,
          'target': value.target,
          'date': value.date,
          'periods': [for (final period in value.periods) period.name],
        },
      ),
    );
  }

  final AccountPreferences<String> owner;
  final PlacePreferenceStore place;
  final CampusPreferenceStore campus;
  final YgdkReminderStore reminder;
  final BykcCourseFilterStore bykcFilter;
  final CgyyReservationDefaultsStore cgyyDefaults;
  final RecentFeatureStore recentFeature;
  final AccountPreferences<TdProgress> tdProgress;
}
