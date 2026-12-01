/// UTC bounds for the calendar date containing [day] in the device's timezone.
/// Like workout/calendar dates, entries regroup in the current device timezone.
({DateTime start, DateTime endExclusive}) foodEntryDayRange(DateTime day) {
  final local = day.toLocal();
  return (
    start: DateTime(local.year, local.month, local.day).toUtc(),
    // Construct the next calendar date, rather than adding 24 elapsed hours.
    // Each midnight can have a different UTC offset across a DST transition.
    endExclusive: DateTime(local.year, local.month, local.day + 1).toUtc(),
  );
}
