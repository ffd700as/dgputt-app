import 'package:dgputt/services/data/aim_insight_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = AimInsightService();
  const aim = Offset(0.5, 0.35);

  /// A small, even cluster centred at [centre] - scatter alike on both axes,
  /// so neither the shape nor (when centred on the aim) the bias stands out.
  List<Offset> clusterAt(Offset centre, {double spread = 0.01}) => [
    centre + Offset(-spread, -spread),
    centre + Offset(spread, spread),
    centre + Offset(-spread, spread),
    centre + Offset(spread, -spread),
    centre,
    centre,
  ];

  AimInsight build(
    List<Offset> shots, {
    Offset? aimPoint = aim,
    double precision = 80,
    double? avgPrecision,
  }) => service.build(
    shots: shots,
    aimPoint: aimPoint,
    precision: precision,
    avgPrecision: avgPrecision,
  );

  test('says so honestly when too few putts were marked', () {
    final insight = build(clusterAt(aim).take(3).toList());
    expect(insight.type, AimInsightType.tooFewShots);
  });

  group('bias', () {
    test('a tight group left of the aim point reads as leaning left', () {
      final insight = build(clusterAt(aim + const Offset(-0.08, 0)));
      expect(insight.type, AimInsightType.biasLeft);
      expect(insight.detail, contains('left'));
      // The lean priced in the accuracy score's own currency:
      // 0.08 / 0.33 of the full 100 points.
      expect(insight.detail, contains('24 accuracy points'));
    });

    test('a tight group right of the aim point reads as leaning right', () {
      final insight = build(clusterAt(aim + const Offset(0.08, 0)));
      expect(insight.type, AimInsightType.biasRight);
    });

    test('above the aim point is high, below is low', () {
      // Image coordinates grow downward, so up on the basket is smaller y.
      expect(
        build(clusterAt(aim + const Offset(0, -0.1))).type,
        AimInsightType.biasHigh,
      );
      expect(
        build(clusterAt(aim + const Offset(0, 0.1))).type,
        AimInsightType.biasLow,
      );
    });

    test('is not available without an aim point', () {
      final insight = build(
        clusterAt(aim + const Offset(-0.08, 0)),
        aimPoint: null,
      );
      expect(insight.type, isNot(AimInsightType.biasLeft));
    });
  });

  group('spread shape', () {
    test('a wide flat group reads as line trouble', () {
      final insight = build(const [
        Offset(0.35, 0.34),
        Offset(0.65, 0.36),
        Offset(0.40, 0.36),
        Offset(0.60, 0.34),
        Offset(0.45, 0.35),
        Offset(0.55, 0.35),
      ]);
      expect(insight.type, AimInsightType.spreadHorizontal);
      expect(insight.detail, contains('line'));
    });

    test('a tall narrow group reads as pace trouble', () {
      final insight = build(const [
        Offset(0.49, 0.20),
        Offset(0.51, 0.50),
        Offset(0.51, 0.25),
        Offset(0.49, 0.45),
        Offset(0.50, 0.30),
        Offset(0.50, 0.40),
      ]);
      expect(insight.type, AimInsightType.spreadVertical);
      expect(insight.detail, contains('pace'));
    });
  });

  group('precision against the player\'s own average', () {
    test('a clearly tighter group than usual reads as precision up', () {
      final insight = build(clusterAt(aim), precision: 86, avgPrecision: 75);
      expect(insight.type, AimInsightType.precisionUp);
      expect(insight.detail, contains('86%'));
      expect(insight.detail, contains('75%'));
    });

    test('a clearly looser group than usual reads as precision down', () {
      final insight = build(clusterAt(aim), precision: 62, avgPrecision: 75);
      expect(insight.type, AimInsightType.precisionDown);
    });
  });

  test('a centred, even, ordinary round is called balanced', () {
    final insight = build(clusterAt(aim), precision: 76, avgPrecision: 75);
    expect(insight.type, AimInsightType.balanced);
  });

  test('the louder feature wins when several are present', () {
    // Off to the left *and* slightly looser than usual - the lean is the
    // decisive read, not the two-point precision dip.
    final insight = build(
      clusterAt(aim + const Offset(-0.08, 0)),
      precision: 73,
      avgPrecision: 75,
    );
    expect(insight.type, AimInsightType.biasLeft);
  });
}
