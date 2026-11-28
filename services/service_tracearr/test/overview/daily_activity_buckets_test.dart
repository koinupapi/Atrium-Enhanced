import 'package:flutter_test/flutter_test.dart';
import 'package:service_tracearr/src/models/tracearr_models.dart';
import 'package:service_tracearr/src/utils/daily_activity_buckets.dart';

void main() {
  test('combines local buckets, fills gaps and excludes eighth day', () {
    final trend = TracearrActivityTrend(
      period: 'week',
      rangeEnd: DateTime(2026, 11, 21, 23),
      plays: [
        TracearrActivityBucket(date: DateTime(2026, 11, 14), count: 99),
        TracearrActivityBucket(date: DateTime(2026, 11, 21), count: 15),
        TracearrActivityBucket(date: DateTime(2026, 11, 21, 6), count: 1),
        TracearrActivityBucket(date: DateTime(2026, 11, 21, 12), count: 2),
        TracearrActivityBucket(date: DateTime(2026, 11, 21, 18), count: 6),
        TracearrActivityBucket(date: DateTime(2026, 11, 15, 23), count: 3),
      ],
    );
    final days = dailyActivityBuckets(trend);
    expect(days.map((b) => b.count), [3, 0, 0, 0, 0, 0, 24]);
    expect(days.first.date, DateTime(2026, 11, 15));
    expect(days.last.date, DateTime(2026, 11, 21));
  });

  test('empty activity spans seven calendar dates across month boundary', () {
    final days = dailyActivityBuckets(
      const TracearrActivityTrend(period: 'week'),
      now: DateTime(2026, 11, 2),
    );
    expect(days.length, 7);
    expect(days.first.date, DateTime(2026, 10, 27));
    expect(days.last.date, DateTime(2026, 11, 2));
    expect(days.every((b) => b.count == 0), isTrue);
  });
}
