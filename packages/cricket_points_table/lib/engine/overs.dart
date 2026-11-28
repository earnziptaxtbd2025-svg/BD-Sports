/// Cricket over notation is NOT decimal: "19.4" = 19 overs + 4 balls.
int oversToBalls(Object? input, [int ballsPerOver = 6]) {
  final s = '$input'.trim();
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(s)) {
    throw RangeError('Invalid overs value "$s"');
  }
  final parts = s.split('.');
  final o = int.parse(parts[0]);
  final extra = parts.length > 1 ? int.parse(parts[1]) : 0;
  if (extra >= ballsPerOver) {
    throw RangeError(
        'Invalid overs value "$s": balls part must be 0-${ballsPerOver - 1}');
  }
  return o * ballsPerOver + extra;
}

String ballsToOvers(int balls, [int ballsPerOver = 6]) {
  if (balls < 0) throw RangeError('Balls must be a non-negative integer');
  return '${balls ~/ ballsPerOver}.${balls % ballsPerOver}';
}
