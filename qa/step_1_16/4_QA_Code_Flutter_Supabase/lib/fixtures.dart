/// Independent reference logic for fixtures and knockout progression (oracle).

class Pairing {
  final String home;
  final String away;
  const Pairing(this.home, this.away);
  @override
  String toString() => '$home vs $away';
}

/// League fixtures by the circle method. Each pair meets exactly once.
List<List<Pairing>> roundRobin(List<String> teams) {
  if (teams.length < 2) throw ArgumentError('At least 2 teams required');
  if (teams.toSet().length != teams.length) {
    throw ArgumentError('Duplicate teams');
  }
  final list = <String?>[...teams];
  if (list.length.isOdd) list.add(null); // bye slot
  final n = list.length;
  final rounds = <List<Pairing>>[];
  for (var r = 0; r < n - 1; r++) {
    final round = <Pairing>[];
    for (var i = 0; i < n ~/ 2; i++) {
      final a = list[i];
      final b = list[n - 1 - i];
      if (a != null && b != null) round.add(Pairing(a, b));
    }
    rounds.add(round);
    final last = list.removeLast();
    list.insert(1, last); // rotate, keeping index 0 fixed
  }
  return rounds;
}

class KoMatch {
  final int round; // 0 = first round
  final int index;
  String? teamA;
  String? teamB;
  String? winner;
  KoMatch(this.round, this.index);
  bool get isBye => round == 0 && winner != null && (teamA == null || teamB == null);
}

/// Single-elimination bracket with standard seeding and byes.
class KnockoutBracket {
  final List<List<KoMatch>> rounds;
  KnockoutBracket._(this.rounds);

  factory KnockoutBracket.generate(List<String> teams) {
    final n = teams.length;
    if (n < 2) throw ArgumentError('At least 2 teams required');
    if (teams.toSet().length != n) throw ArgumentError('Duplicate teams');
    var size = 2;
    while (size < n) {
      size *= 2;
    }
    var seeds = <int>[1, 2];
    while (seeds.length < size) {
      final total = seeds.length * 2;
      final next = <int>[];
      for (final s in seeds) {
        next.add(s);
        next.add(total + 1 - s);
      }
      seeds = next;
    }
    var roundCount = 0;
    for (var s = size; s > 1; s ~/= 2) {
      roundCount++;
    }
    final rounds = <List<KoMatch>>[];
    for (var r = 0; r < roundCount; r++) {
      final count = size >> (r + 1);
      rounds.add([for (var i = 0; i < count; i++) KoMatch(r, i)]);
    }
    for (var i = 0; i < size ~/ 2; i++) {
      final a = seeds[2 * i];
      final b = seeds[2 * i + 1];
      rounds[0][i].teamA = a <= n ? teams[a - 1] : null;
      rounds[0][i].teamB = b <= n ? teams[b - 1] : null;
    }
    final bracket = KnockoutBracket._(rounds);
    for (final m in rounds[0]) {
      if (m.teamA == null || m.teamB == null) {
        bracket._setWinner(m, (m.teamA ?? m.teamB)!);
      }
    }
    return bracket;
  }

  int get totalMatches => rounds.fold(0, (s, r) => s + r.length);

  /// The Champion exists only when the Final has a confirmed winner.
  String? get champion => rounds.last.single.winner;

  String roundName(int round) {
    final remaining = rounds.length - round;
    if (remaining == 1) return 'Final';
    if (remaining == 2) return 'Semi-Final';
    if (remaining == 3) return 'Quarter-Final';
    return 'Round of ${1 << remaining}';
  }

  /// Submit (or correct) a result.
  /// - same winner again: no-op (idempotent duplicate protection)
  /// - winner not in the match: ArgumentError
  /// - participants not decided yet: StateError
  /// - correcting after the next match already has a result: StateError
  void submitResult(int round, int index, String winner) {
    final m = rounds[round][index];
    if (m.teamA == null || m.teamB == null) {
      throw StateError('Match participants are not decided yet');
    }
    if (winner != m.teamA && winner != m.teamB) {
      throw ArgumentError('$winner is not playing in this match');
    }
    if (m.winner == winner) return;
    if (m.winner != null && round < rounds.length - 1) {
      final next = rounds[round + 1][index ~/ 2];
      if (next.winner != null) {
        throw StateError('Cannot correct: the next match already has a result');
      }
    }
    _setWinner(m, winner);
  }

  void _setWinner(KoMatch m, String winner) {
    m.winner = winner;
    if (m.round < rounds.length - 1) {
      final next = rounds[m.round + 1][m.index ~/ 2];
      if (m.index.isEven) {
        next.teamA = winner;
      } else {
        next.teamB = winner;
      }
    }
  }
}
