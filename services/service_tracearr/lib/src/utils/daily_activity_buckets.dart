import '../models/tracearr_models.dart';

/// Groups server-local weekly buckets into the seven calendar days ending
/// on the response's end date (or today if the range is absent).
/// Offset-free bucket labels are already in the requested local timezone.
List<TracearrActivityBucket> dailyActivityBuckets(
  TracearrActivityTrend trend, {
  DateTime? now,
}) {
  final end = (trend.rangeEnd ?? now ?? DateTime.now()).toLocal();
  final days = [
    for (var i = 6; i >= 0; i--)
      DateTime(end.year, end.month, end.day - i),
  ];
  final counts = {for (final day in days) day: 0};
  for (final bucket in trend.plays) {
    final date = bucket.date?.toLocal();
    if (date == null) continue;
    final day = DateTime(date.year, date.month, date.day);
    if (counts.containsKey(day)) {
      counts[day] = counts[day]! + bucket.count;
    }
  }
  return [
    for (final day in days)
      TracearrActivityBucket(date: day, count: counts[day]!),
  ];
}
