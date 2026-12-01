/// Presentation time is anchored to a configured local date. Workout elapsed
/// time remains the session controller's separate monotonic clock.
class DemoClock {
  final DateTime referenceTime;
  final Duration Function() _elapsed;
  final Stopwatch? _watch;
  Duration _origin = Duration.zero;

  DemoClock._(this.referenceTime, this._elapsed, this._watch);

  factory DemoClock({
    required DateTime referenceTime,
    Duration Function()? elapsed,
  }) {
    final watch = elapsed == null ? (Stopwatch()..start()) : null;
    return DemoClock._(
      referenceTime.toLocal(),
      elapsed ?? () => watch!.elapsed,
      watch,
    );
  }

  factory DemoClock.fromEnvironment() => DemoClock.forDate(
    const String.fromEnvironment(
      'DIGIGYM_DEMO_DATE',
      defaultValue: '2026-11-17',
    ),
  );

  factory DemoClock.forDate(String date, {Duration Function()? elapsed}) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
      throw ArgumentError.value(date, 'date', 'Use yyyy-MM-dd.');
    }
    final parts = date.split('-').map(int.parse).toList();
    final reference = DateTime(parts[0], parts[1], parts[2], 12);
    if (parts[0] < 1 ||
        reference.year != parts[0] ||
        reference.month != parts[1] ||
        reference.day != parts[2]) {
      throw ArgumentError.value(date, 'date', 'Use a valid calendar date.');
    }
    return DemoClock(referenceTime: reference, elapsed: elapsed);
  }

  DateTime get referenceDay =>
      DateTime(referenceTime.year, referenceTime.month, referenceTime.day);

  DateTime now() => referenceTime.add(_elapsed() - _origin);

  /// Return to the configured presentation date without changing the workout
  /// controller's independent monotonic timer.
  void reset() => _origin = _elapsed();

  void dispose() => _watch?.stop();
}
