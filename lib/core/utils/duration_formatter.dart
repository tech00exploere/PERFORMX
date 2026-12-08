class DurationFormatter {
  /// Formats duration for compact UI elements such as calendar grid cells.
  /// Examples:
  ///   0 -> ''
  ///  45 -> '45m'
  ///  60 -> '1h'
  ///  75 -> '1h 15m'
  ///  90 -> '1.5h'
  /// 135 -> '2h 15m'
  /// 180 -> '3h'
  /// 210 -> '3.5h'
  static String formatShort(int minutes) {
    if (minutes <= 0) return '';
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;

    if (hrs == 0) return '${mins}m';
    if (mins == 0) return '${hrs}h';
    if (mins == 30) return '${hrs}.5h';
    return '${hrs}h ${mins}m';
  }

  /// Formats duration for detailed card headers and labels.
  /// Examples:
  ///   0 -> '0 mins'
  ///  45 -> '45 mins'
  ///  60 -> '1 hrs'
  ///  90 -> '1 hrs 30 mins'
  static String formatLong(int minutes) {
    if (minutes <= 0) return '0 mins';
    final hrs = minutes ~/ 60;
    final mins = minutes % 60;

    if (hrs == 0) return '$mins mins';
    if (mins == 0) return '$hrs hrs';
    return '$hrs hrs $mins mins';
  }
}
