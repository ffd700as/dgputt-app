import 'package:flutter/gestures.dart';

double? c1xScore(List hitsPerDst, List puttsPerDst) {
  if (hitsPerDst.length < 7 || puttsPerDst.length < 7) {
    return 0.0;
  }

  double c1xScore;

  if (puttsPerDst[0] == 0) {
    c1xScore =
        (0.7 +
            3 / 2 * (hitsPerDst[1] / puttsPerDst[1]) +
            (hitsPerDst[2] / puttsPerDst[2]) +
            (hitsPerDst[3] / puttsPerDst[3]) +
            (hitsPerDst[4] / puttsPerDst[4]) +
            (hitsPerDst[5] / puttsPerDst[5]) +
            (hitsPerDst[6] / puttsPerDst[6]) / 2) /
        6.7 *
        100;
  } else {
    c1xScore =
        (0.2 +
            (hitsPerDst[0] / puttsPerDst[0]) +
            (hitsPerDst[1] / puttsPerDst[1]) +
            (hitsPerDst[2] / puttsPerDst[2]) +
            (hitsPerDst[3] / puttsPerDst[3]) +
            (hitsPerDst[4] / puttsPerDst[4]) +
            (hitsPerDst[5] / puttsPerDst[5]) +
            (hitsPerDst[6] / puttsPerDst[6]) / 2) /
        6.7 *
        100;
  }
  return c1xScore.isNaN ? null : c1xScore;
}

double? c1CoreScore(List hitsPerDst, List puttsPerDst) {
  if (hitsPerDst.length < 7 || puttsPerDst.length < 7) {
    return 0.0;
  }

  double c1CoreScore =
      ((hitsPerDst[1] / puttsPerDst[1]) +
          (hitsPerDst[2] / puttsPerDst[2]) +
          (hitsPerDst[3] / puttsPerDst[3])) /
      3 *
      100;
  return c1CoreScore.isNaN ? null : c1CoreScore;
}

double? c1EdgeScore(List hitsPerDst, List puttsPerDst) {
  if (hitsPerDst.length < 7 || puttsPerDst.length < 7) {
    return 0.0;
  }

  double c1EdgeScore =
      ((hitsPerDst[4] / puttsPerDst[4]) +
          (hitsPerDst[5] / puttsPerDst[5]) +
          (hitsPerDst[6] / puttsPerDst[6])) /
      3 *
      100;
  return c1EdgeScore.isNaN ? null : c1EdgeScore;
}

double weightedDst(List puttsPerDst, bool feet) {
  if (puttsPerDst.length < 7) {
    return 0.0;
  }

  double weightedDst = 0;
  double ikkeNoe = 0.0;
  double putts = 0.0;

  for (int i = 0; i <= 6; i++) {
    ikkeNoe += puttsPerDst[i] * (i + 4);
    putts += puttsPerDst[i];
  }
  weightedDst = ikkeNoe / putts;
  return weightedDst.isNaN
      ? 0.0
      : feet
      ? weightedDst * 3.28084
      : weightedDst;
}

double nineteePercentDst(List hitsPerDst, List puttsPerDst, bool feet) {
  if (hitsPerDst.length < 7 || puttsPerDst.length < 7) {
    return 0.0;
  }

  double lastGreaterThan90 = 1;
  double firstLessThan90 = 0;
  int lastGreaterThan90Distance =
      -1; // Denne holder på indexen, ikke selve distansen
  int firstLessThan90Distance = -1; // Samme her

  for (int i = 0; i <= 6; i++) {
    double hitPercent = hitsPerDst[i].toDouble() / puttsPerDst[i].toDouble();

    if (hitPercent >= 0.9) {
      lastGreaterThan90 = hitPercent;
      lastGreaterThan90Distance = i;
      firstLessThan90 = hitPercent - 0.2;
      firstLessThan90Distance = i + 1;
    } else if (hitPercent < 0.9) {
      firstLessThan90 = hitPercent;
      firstLessThan90Distance = i;
      break; // Stopper så snart vi finner første resultat under 90% etter et resultat over 90%
    }
  }

  if (firstLessThan90Distance != -1) {
    // Konverterer indeksene til faktiske distanser (4 meter på indeks 0, 10 meter på indeks 6)
    double actualLastDistance = 4.0 + lastGreaterThan90Distance;
    double actualFirstDistance = 4.0 + firstLessThan90Distance;

    // Interpolerer for å finne distansen hvor treffprosenten er nøyaktig 90%
    double interpolatedDistance =
        actualLastDistance +
        ((0.9 - lastGreaterThan90) / (firstLessThan90 - lastGreaterThan90)) *
            (actualFirstDistance - actualLastDistance);

    return interpolatedDistance.isNaN
        ? 0.0
        : feet
        ? interpolatedDistance * 3.28084
        : interpolatedDistance;
  }
  return 0.0;
}

double coreSlope(List hitsPerDst, List puttsPerDst) {
  LeastSquaresSolver c1xScoreFromLeastSquaresSolver = LeastSquaresSolver(
    [5.0, 6.0, 7.0],
    [
      (hitsPerDst[1] / puttsPerDst[1] ?? 0),
      (hitsPerDst[2] / puttsPerDst[2] ?? 0),
      (hitsPerDst[3] / puttsPerDst[3] ?? 0),
    ],
    [1, 1, 1],
  );

  var polynomialfit = c1xScoreFromLeastSquaresSolver.solve(1)!;
  List<double> coeff = polynomialfit.coefficients;
  var b = coeff[1] * 100;

  double coreSlope = b;

  return coreSlope.isNaN ? 0.0 : coreSlope;
}

double edgeSlope(List hitsPerDst, List puttsPerDst) {
  LeastSquaresSolver c1xScoreFromLeastSquaresSolver = LeastSquaresSolver(
    [8.0, 9.0, 10.0],
    [
      (hitsPerDst[4] / puttsPerDst[4] ?? 0),
      (hitsPerDst[5] / puttsPerDst[5] ?? 0),
      (hitsPerDst[6] / puttsPerDst[6] ?? 0),
    ],
    [1, 1, 1],
  );

  var polynomialfit = c1xScoreFromLeastSquaresSolver.solve(1)!;
  List<double> coeff = polynomialfit.coefficients;
  var b = coeff[1] * 100;

  double edgeSlope = b;

  return edgeSlope.isNaN ? 0.0 : edgeSlope;
}
