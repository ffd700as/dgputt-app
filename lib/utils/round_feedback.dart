import 'package:material_ui/material_ui.dart';

import '../models/round/round.dart';
import 'shot_stats.dart';

/// Utility to generate a short textual summary of a round.
class _Tip {
  final String text;
  final double score;
  final String? bias;
  _Tip(this.text, this.score, [this.bias]);
}

class RoundFeedback {
  /// Generate feedback text based on [putts] and the user's [aim] point.
  static String generate(List<RoundPutt> putts, Offset? aim) {
    if (putts.isEmpty) return 'No putts recorded.';

    // Build Shot lists from hit/miss coordinates
    final shots = <Shot>[];
    final c1Shots = <Shot>[];
    for (final p in putts) {
      final x = p.hitX ?? p.missX;
      final y = p.hitY ?? p.missY;
      if (x != null && y != null) {
        final shot = Shot(x, y);
        shots.add(shot);
        if (p.dstIndex >= 2 && p.dstIndex <= 4) {
          c1Shots.add(shot);
        }
      }
    }

    // Compute C1 stats (core/edge) and C2 stats from dstIndex.
    int c1CoreAttempts = 0, c1CoreHits = 0;
    int c1EdgeAttempts = 0, c1EdgeHits = 0;
    int c1xAttempts = 0, c1xHits = 0;
    int c2Attempts = 0, c2Hits = 0;
    for (final p in putts) {
      final i = p.dstIndex;
      if (i >= 2 && i <= 4) {
        c1xAttempts++;
        if (i == 2 || i == 3) {
          c1CoreAttempts++;
          if (p.hit) c1CoreHits++;
        } else if (i == 4) {
          c1EdgeAttempts++;
          if (p.hit) c1EdgeHits++;
        }
        if (p.hit) c1xHits++;
      } else if (i == 5 || i == 6) {
        c2Attempts++;
        if (p.hit) c2Hits++;
      }
    }
    double pct(int hits, int atts) => atts == 0 ? 0 : (hits / atts) * 100.0;
    final c1CorePct = pct(c1CoreHits, c1CoreAttempts);
    final c1EdgePct = pct(c1EdgeHits, c1EdgeAttempts);
    final c1xPct = pct(c1xHits, c1xAttempts);
    final c2Pct = pct(c2Hits, c2Attempts);

    if (shots.isEmpty || aim == null) {
      // Still provide something useful based on C1/C2 stats only.
      final b = StringBuffer();
      if (c1xAttempts + c2Attempts == 0) {
        return 'Not enough location data to generate feedback.';
      }
      if (c1xAttempts > 0) {
        b.writeln('C1x: ${c1xPct.toStringAsFixed(0)}% ($c1xHits/$c1xAttempts)');
        if (c1CoreAttempts > 0) {
          b.writeln(
            '  • core: ${c1CorePct.toStringAsFixed(0)}% ($c1CoreHits/$c1CoreAttempts)',
          );
        }
        if (c1EdgeAttempts > 0) {
          b.writeln(
            '  • edge: ${c1EdgePct.toStringAsFixed(0)}% ($c1EdgeHits/$c1EdgeAttempts)',
          );
        }
      }
      if (c2Attempts > 0) {
        if (b.isNotEmpty) b.writeln();
        b.writeln(
          'Circle 2: ${c2Pct.toStringAsFixed(0)} % ($c2Attempts putts)',
        );
      }
      if (c1xPct < 75 && c1xAttempts >= 20) {
        b.writeln(
          'Try a short "Twenty" set focusing on a steady stance and a smooth follow‑through.',
        );
      }
      if (c2Attempts >= 6 && c2Pct < 35) {
        b.writeln(
          'For C2, work on height and pace. Aim for an apex above the band and finish the wrist.',
        );
      }
      return b.toString().trim();
    }

    // Mean bias relative to aim (prefer C1 shots if available)
    final baseShots = c1Shots.isNotEmpty ? c1Shots : shots;
    final meanX =
        baseShots.map((s) => s.x).reduce((a, b) => a + b) / baseShots.length;
    final meanY =
        baseShots.map((s) => s.y).reduce((a, b) => a + b) / baseShots.length;
    final dx = meanX - aim.dx; // + = right of aim
    final dy = aim.dy - meanY; // + = above aim

    // Accuracy & precision (again using C1 shots if available)
    final accuracy = ShotStats.accuracyScore(baseShots, aim, 0.33);
    final precision = ShotStats.precisionScore(baseShots, 0.33);

    final buf = StringBuffer();
    // Collect positives and improvement points for C1x
    final List<String> goodC1 = [];
    final List<String> badC1 = [];

    // Helper for selecting concise, high‑value tips
    final List<_Tip> scoredTips = [];
    final List<_Tip> scoredStyle = [];
    void addTip(String text, double score, [String? bias]) =>
        scoredTips.add(_Tip(text, score, bias));
    void addStyle(String text, double score) =>
        scoredStyle.add(_Tip(text, score));

    // Start with C1 statistics
    buf.writeln('C1x: ${c1xPct.toStringAsFixed(0)}% ($c1xHits/$c1xAttempts)');
    if (c1CoreAttempts > 0) {
      buf.writeln(
        '  • core: ${c1CorePct.toStringAsFixed(0)}% ($c1CoreHits/$c1CoreAttempts)',
      );
    }
    if (c1EdgeAttempts > 0) {
      buf.writeln(
        '  • edge: ${c1EdgePct.toStringAsFixed(0)}% ($c1EdgeHits/$c1EdgeAttempts)',
      );
    }
    buf.writeln(); // vertical space before bullet lists

    // Evaluate accuracy for C1
    if (accuracy >= 80) {
      goodC1.add('Your accuracy was strong today-nice work.');
    } else if (accuracy >= 60) {
      badC1.add('Try to focus on a single link on your aim point each putt.');
    } else {
      badC1.add(
        'Focus on a single link on your aim point and commit to hitting it every time.',
      );
    }

    const t = 0.02; // directional threshold in normalized screen units
    String qualifier(double diff) {
      final a = diff.abs();
      if (a < 0.05) return 'slightly ';
      if (a < 0.10) return '';
      return 'well ';
    }

    final descriptions = <String>[];
    if (dx.abs() > t) {
      final dir = dx > 0 ? 'right' : 'left';
      descriptions.add('${qualifier(dx)}$dir');
    }
    if (dy.abs() > t) {
      final dir = dy > 0 ? 'high' : 'low';
      descriptions.add('${qualifier(dy)}$dir');
    }
    if (descriptions.isNotEmpty) {
      badC1.add('Your putts tended ${descriptions.join(' & ')} of your aim.');
    } else {
      goodC1.add('You aimed right where you intended.');
    }

    if (precision >= 80) {
      goodC1.add('Your putts clustered nicely.');
    } else if (precision < 60) {
      badC1.add('Your grouping spread out; repeat the same stance and tempo.');
    }

    // Tailored improvement tips (scored, concise)
    // We score by magnitude and deficits, then pick top few.
    final ax = dx.abs();
    final ay = dy.abs();

    // Directional
    if (dx > t) {
      addTip(
        'Hand straight to aim point; avoid opening wrist.',
        0.6 + ax,
        'Right bias',
      );
      addTip(
        'Front toe a touch left; square shoulders.',
        0.5 + ax,
        'Right bias',
      );
    } else if (dx < -t) {
      addTip(
        'Finish on center line - don’t pull across.',
        0.6 + ax,
        'Left bias',
      );
      addTip('Elbow under hand; extend fully.', 0.5 + ax, 'Left bias');
    }
    if (dy > t) {
      addTip('Aim a lower link; smooth weight shift.', 0.6 + ay, 'High bias');
      addTip('Lower release, same follow‑through.', 0.5 + ay, 'High bias');
    } else if (dy < -t) {
      addTip('Chin up, drive with legs for lift.', 0.6 + ay, 'Low bias');
      addTip('Pick an apex and commit upward.', 0.5 + ay, 'Low bias');
    }

    // Grouping
    if (precision < 60) {
      addTip('Same breath, stance and tempo each putt.', 0.7, 'Grouping');
    }

    // Range‑specific
    if (c1xAttempts >= 10 && c1xPct < 80) {
      addTip(
        'From C1x: firm follow‑through to the pole.',
        0.65 + (80 - c1xPct) / 100,
        'C1x',
      );
    }
    if (c2Attempts >= 6 && c2Pct < 35) {
      addTip(
        'From C2: more height and spin, finish wrist.',
        0.65 + (35 - c2Pct) / 100,
        'C2',
      );
    }

    // Style ideas (scored)
    if (c2Attempts >= 6 && c2Pct < 30) {
      addStyle('Add spin from C2/headwind.', 0.7);
    }
    if (dx.abs() > t && precision >= 60) {
      addStyle('Try straddle to center swing plane.', 0.6);
    }
    if (dy < -t) {
      addStyle('More knee drive or taller finish for lift.', 0.6);
    }

    // Select top N concise tips
    final topTips = scoredTips.take(2).toList();
    for (final tip in topTips) {
      if (tip.bias != null) {
        badC1.add('${tip.text} (${tip.bias})');
      } else {
        badC1.add(tip.text);
      }
    }

    scoredStyle.sort((a, b) => b.score.compareTo(a.score));
    final topStyle = scoredStyle.isNotEmpty ? scoredStyle.first.text : null;
    if (topStyle != null) {
      badC1.add('Style: $topStyle');
    }

    // Ensure descriptive bias observation appears first in the list
    final int biasIdx = badC1.indexWhere(
      (s) => s.toLowerCase().contains('putts tended'),
    );
    if (biasIdx > 0) {
      final desc = badC1.removeAt(biasIdx);
      badC1.insert(0, desc);
    }

    // Tailored improvement tips (scored, concise)

    // Render grouped C1 feedback
    if (goodC1.isEmpty) {
      goodC1.add('Overall you had an ok round on the putting green.');
    }

    // Summary lines: one positive, one “could be better”
    final String summaryGood = goodC1.first;
    goodC1.removeAt(0);
    final String? summaryBad = badC1.isNotEmpty ? badC1.removeAt(0) : null;

    // If the first candidate is a tip (“Pick one link…” or “Aim for…”) move it back into tips
    String? finalSummaryBad = summaryBad;
    if (finalSummaryBad != null &&
        (finalSummaryBad.startsWith('Pick one link') ||
            finalSummaryBad.startsWith('Try to focus') ||
            finalSummaryBad.startsWith('Focus on') ||
            finalSummaryBad.startsWith('Aim for'))) {
      badC1.insert(0, finalSummaryBad); // treat as tip instead
      finalSummaryBad = badC1.isNotEmpty ? badC1.removeAt(0) : null;
    }

    buf.writeln(summaryGood);
    if (finalSummaryBad != null) buf.writeln(finalSummaryBad);
    buf.writeln(); // blank line before tips

    // “What to work on” – max 3 tips
    final workTips = badC1.take(3);
    if (workTips.isNotEmpty) {
      buf.writeln('  What to work on:');
      for (final tip in workTips) {
        buf.writeln('  • $tip');
      }
    }

    // Vertical space before C2 section
    buf.writeln();

    // C2 feedback
    if (c2Attempts > 0) {
      buf.writeln('C2: ${c2Pct.toStringAsFixed(0)}% ($c2Hits/$c2Attempts)');

      final List<String> goodC2 = [];
      final List<String> badC2 = [];

      if (c2Pct >= 35) {
        goodC2.add('You showed solid touch from distance.');
      } else {
        badC2.add('From C2, adding both height and pace will help.');
      }
      if (goodC2.isEmpty) {
        goodC2.add('Overall, nice effort from distance.');
      }

      // Summary lines
      final String summaryGoodC2 = goodC2.first;
      goodC2.removeAt(0);
      final String? summaryBadC2 = badC2.isNotEmpty ? badC2.removeAt(0) : null;

      String? finalSummaryBadC2 = summaryBadC2;
      if (finalSummaryBadC2 != null &&
          (finalSummaryBadC2.startsWith('Pick one link') ||
              finalSummaryBadC2.startsWith('Try to focus') ||
              finalSummaryBadC2.startsWith('Focus on') ||
              finalSummaryBadC2.startsWith('Aim for'))) {
        badC2.insert(0, finalSummaryBadC2);
        finalSummaryBadC2 = badC2.isNotEmpty ? badC2.removeAt(0) : null;
      }

      buf.writeln(summaryGoodC2);
      if (finalSummaryBadC2 != null) buf.writeln(finalSummaryBadC2);
      buf.writeln(); // blank line before tips

      // “What to work on” – max 3 tips
      final workTipsC2 = badC2.take(3);
      if (workTipsC2.isNotEmpty) {
        buf.writeln('  What to work on:');
        for (final tip in workTipsC2) {
          buf.writeln('  • $tip');
        }
      }

      buf.writeln(); // vertical space after C2
    }

    return buf.toString().trim();
  }
}
