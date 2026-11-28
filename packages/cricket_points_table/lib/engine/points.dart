class PointsRules {
  final int win;
  final int loss;
  final int noResult;
  final int tie;
  const PointsRules(
      {required this.win,
      required this.loss,
      required this.noResult,
      required this.tie});

  @override
  bool operator ==(Object other) =>
      other is PointsRules &&
      other.win == win &&
      other.loss == loss &&
      other.noResult == noResult &&
      other.tie == tie;

  @override
  int get hashCode => Object.hash(win, loss, noResult, tie);
}

const defaultPoints = PointsRules(win: 2, loss: 0, noResult: 1, tie: 1);

/// Tournament configuration wins; defaults apply only to unset (null) values.
PointsRules resolvePoints({int? win, int? loss, int? noResult, int? tie}) {
  final rules = PointsRules(
    win: win ?? defaultPoints.win,
    loss: loss ?? defaultPoints.loss,
    noResult: noResult ?? defaultPoints.noResult,
    tie: tie ?? defaultPoints.tie,
  );
  final all = {
    'win': rules.win,
    'loss': rules.loss,
    'noResult': rules.noResult,
    'tie': rules.tie
  };
  all.forEach((k, v) {
    if (v < 0) throw RangeError('Invalid points rule $k: $v');
  });
  return rules;
}

int calcPoints(
    {required int w,
    required int l,
    required int a,
    required int t,
    required PointsRules rules}) {
  return w * rules.win + l * rules.loss + a * rules.noResult + t * rules.tie;
}
