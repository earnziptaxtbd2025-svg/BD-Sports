// Pure bracket maths. No I/O. Positions are 0-based; rounds are 1-based (1 = first round).

/// Round type by number of teams still in the round.
const Map<int, String> roundTypes = {
  2: 'FINAL',
  4: 'SEMI_FINAL',
  8: 'QUARTER_FINAL',
  16: 'ROUND_OF_16',
  32: 'ROUND_OF_32',
};

/// Human readable round names.
const Map<String, String> roundLabels = {
  'ROUND_OF_32': 'Round of 32',
  'ROUND_OF_16': 'Round of 16',
  'QUARTER_FINAL': 'Quarter-Final',
  'SEMI_FINAL': 'Semi-Final',
  'FINAL': 'Final',
  'THIRD_PLACE': 'Third place',
};

const int minTeams = 2;
const int maxTeams = 32;

bool isSupportedTeamCount(int n) => n >= minTeams && n <= maxTeams;

/// Smallest power-of-two bracket that fits [teamCount] teams (extra slots become byes).
int bracketSize(int teamCount) {
  var s = 2;
  while (s < teamCount) {
    s *= 2;
  }
  return s;
}

/// log2 of a power of two.
int log2OfPowerOfTwo(int n) => n.bitLength - 1;

/// Bit-reversal order of first-round positions: byes are spread evenly across the bracket (0, half, quarter, ...).
List<int> byeOrder(int slots) {
  var bits = 0;
  while ((1 << bits) < slots) {
    bits++;
  }
  int rev(int i) {
    var r = 0;
    for (var b = 0; b < bits; b++) {
      if ((i & (1 << b)) != 0) r |= 1 << (bits - 1 - b);
    }
    return r;
  }

  return List<int>.generate(slots, rev);
}

/// One match of the explicit progression map.
class SkeletonSlot {
  const SkeletonSlot({
    required this.roundNumber,
    required this.roundType,
    required this.bracketPosition,
    this.nextRoundNumber,
    this.nextPosition,
    this.nextSlot,
    this.loserNextRoundNumber,
    this.loserNextPosition,
    this.loserNextSlot,
  });

  final int roundNumber;
  final String roundType;
  final int bracketPosition;
  final int? nextRoundNumber;
  final int? nextPosition;
  final String? nextSlot;
  final int? loserNextRoundNumber;
  final int? loserNextPosition;
  final String? loserNextSlot;
}

/// Explicit progression map for a bracket of [size] slots (power of two, 2..32).
List<SkeletonSlot> buildSkeleton(int size, {bool thirdPlace = false}) {
  if (size < 2 || size > maxTeams || (size & (size - 1)) != 0) {
    throw RangeError('Unsupported bracket size $size. Use a power of two between 2 and $maxTeams.');
  }
  if (thirdPlace && size < 4) throw RangeError('A third-place match needs at least 4 teams.');
  final rounds = log2OfPowerOfTwo(size);
  final out = <SkeletonSlot>[];
  for (var r = 1; r <= rounds; r++) {
    final teamsInRound = size ~/ (1 << (r - 1));
    for (var p = 0; p < teamsInRound ~/ 2; p++) {
      final last = r == rounds;
      final semi = thirdPlace && teamsInRound == 4;
      out.add(SkeletonSlot(
        roundNumber: r,
        roundType: roundTypes[teamsInRound]!,
        bracketPosition: p,
        nextRoundNumber: last ? null : r + 1,
        nextPosition: last ? null : p ~/ 2,
        nextSlot: last ? null : (p % 2 == 0 ? 'A' : 'B'),
        loserNextRoundNumber: semi ? rounds : null,
        loserNextPosition: semi ? 1 : null,
        loserNextSlot: semi ? (p == 0 ? 'A' : 'B') : null,
      ));
    }
  }
  if (thirdPlace) {
    out.add(SkeletonSlot(roundNumber: rounds, roundType: 'THIRD_PLACE', bracketPosition: 1));
  }
  return out;
}
