// dgputt animated splash.
//
// The wordmark "dgputt" fades in, u/t/t are pulled into the middle while
// d, g and p melt together into the dgp mark, the yellow disc blooms from the
// centre (inverting the mark to dark), and the mark glitches between dark,
// purple and blue before [DgputtSplash.onFinished] fires.
//
// Wired in from main_dev.dart / main_prod.dart via [DgputtStartup], so it
// starts on the first frame while Firebase is still initialising.
// The native launch screen (flutter_native_splash in pubspec.yaml) is a plain
// #212121 so it hands over to the first frame of this animation seamlessly.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

/// Fixed logo colours. These are brand constants, not theme tokens: the logo
/// looks the same in light and dark mode.
class DgputtColors {
  static const yellow = Color(0xFFFFD700);
  static const dark = Color(0xFF212121);
  static const purple = Color(0xFF801FAD);
  static const blue = Color(0xFF2DA4FA);
}

/// Shows the animated splash. Calls [onFinished] once when the animation ends.
class DgputtSplash extends StatefulWidget {
  const DgputtSplash({
    super.key,
    this.onFinished,
    this.speed = 1.0,
    this.repeat = false,
    this.background = DgputtColors.dark,
  });

  /// Called once when the sequence has played to the end.
  final VoidCallback? onFinished;

  /// 1.0 = 4.25 s. 1.25 gives a snappier 3.4 s splash.
  final double speed;

  /// Loop forever (for previewing/tuning). [onFinished] is not called.
  final bool repeat;

  /// Stage colour. Match this to the native launch screen colour.
  final Color background;

  @override
  State<DgputtSplash> createState() => _DgputtSplashState();
}

class _DgputtSplashState extends State<DgputtSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;
  bool _reportedDone = false;
  final _clock = Stopwatch();

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
          vsync: this,
          duration: Duration(
            milliseconds: (_Timeline.end / widget.speed).round(),
          ),
          // Play at full length even when the system animation scale is off
          // (Android developer options / "Remove animations"). With the default
          // behaviour Flutter runs the controller 20x faster and the splash is
          // over before it is seen. Users who asked for less motion get the
          // static logo below instead.
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) _done();
        });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    _clock.start();
    if (kDebugMode) {
      debugPrint('DgputtSplash: start (reduceMotion: $reduceMotion)');
    }
    if (reduceMotion) {
      // Show the finished logo, no melt or glitch, then move on.
      _controller.value = _Timeline.rest / _Timeline.end;
      Future.delayed(const Duration(milliseconds: 1200), _done);
    } else if (widget.repeat) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  void _done() {
    if (!mounted || _reportedDone || widget.repeat) return;
    _reportedDone = true;
    if (kDebugMode) {
      debugPrint('DgputtSplash: done after ${_clock.elapsedMilliseconds} ms');
    }
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'dgputt',
      image: true,
      child: ColoredBox(
        color: widget.background,
        child: SizedBox.expand(
          child: CustomPaint(
            painter: _DgputtPainter(
              animation: _controller,
              background: widget.background,
              repeat: widget.repeat,
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's root widget during start-up.
///
/// Plays [DgputtSplash] from the very first frame while [load] runs (Firebase,
/// push setup …). When [load] completes, the widget it returns (the app, or a
/// failure screen) is mounted underneath. Once the animation has also
/// finished, the splash fades out and is removed. If [load] takes longer than
/// the animation, the finished logo stays up until it completes.
class DgputtStartup extends StatefulWidget {
  const DgputtStartup({super.key, required this.load, this.speed = 1.0});

  /// Start-up work. Resolves to the widget to show; should not throw.
  final Future<Widget> load;
  final double speed;

  @override
  State<DgputtStartup> createState() => _DgputtStartupState();
}

class _DgputtStartupState extends State<DgputtStartup> {
  Widget? _app;
  bool _animDone = false;
  bool _removed = false;

  // Light status/nav bar icons on the dark stage, whatever the app theme.
  static const _barStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    systemNavigationBarIconBrightness: Brightness.light,
  );

  @override
  void initState() {
    super.initState();
    widget.load.then(
      (app) {
        if (mounted) setState(() => _app = app);
      },
      onError: (Object e, StackTrace stack) {
        debugPrint('DgputtStartup: load failed: $e\n$stack');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = _app;
    final hide = _animDone && app != null;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (app != null) ExcludeSemantics(excluding: !hide, child: app),
          if (!_removed)
            IgnorePointer(
              ignoring: hide,
              child: AbsorbPointer(
                child: AnimatedOpacity(
                  opacity: hide ? 0 : 1,
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeIn,
                  onEnd: () => setState(() => _removed = true),
                  child: AnnotatedRegion<SystemUiOverlayStyle>(
                    value: _barStyle,
                    child: DgputtSplash(
                      speed: widget.speed,
                      onFinished: () => setState(() => _animDone = true),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Timeline (milliseconds at speed 1.0)

class _Timeline {
  static const double end = 4250;

  /// Logo fully formed, before any glitch.
  static const double rest = 3300;

  /// Glitch bursts: (start, duration).
  static const bursts = <(double, double)>[(3500.0, 300.0), (3920.0, 110.0)];
}

// ---------------------------------------------------------------------------
// Painter
//
// Coordinates follow the original dgputt.svg (2100 × 666). The merged mark is
// drawn in the logo's own units (Frame 1.svg, bowl centre at 0,0) scaled by
// 0.38, which is exactly the ratio between the two files.

class _DgputtPainter extends CustomPainter {
  _DgputtPainter({
    required this.animation,
    required this.background,
    required this.repeat,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color background;
  final bool repeat;

  static const double _cx = 1050, _cy = 333, _s = 0.38;
  static const double _discR = 1079.5 * _s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value * _Timeline.end;
    final view = math.min(size.width, size.height) / 1200;
    final k = 0.5 + 0.5 * _inOutCubic(_clamp((t - 1500) / 1700));
    final scale = view * k;

    final fade = repeat ? _clamp((t - (_Timeline.end - 380)) / 330) : 0.0;
    if (fade > 0) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(0, 0, 0, 1 - fade),
      );
    }

    // Gooey melt: blur + alpha threshold on the wordmark layer.
    final std = 18 * math.sin(math.pi * _clamp((t - 1450) / 1000));
    final goo = std > 0.25;
    if (goo) {
      final sigma = std * scale;
      canvas.saveLayer(
        Offset.zero & size,
        Paint()
          ..imageFilter = ui.ImageFilter.compose(
            outer: const ColorFilter.matrix(<double>[
              1, 0, 0, 0, 0, //
              0, 1, 0, 0, 0, //
              0, 0, 1, 0, 0, //
              0, 0, 0, 18, -1785, // alpha × 18 − 7 (offset in 0–255 space)
            ]),
            // decal: fade to transparent past the edges. The default (clamp)
            // smears the outermost pixels and leaves a hard edge on the
            // left and top of the d.
            inner: ui.ImageFilter.blur(
              sigmaX: sigma,
              sigmaY: sigma,
              tileMode: TileMode.decal,
            ),
          ),
      );
    }

    canvas.save();
    _camera(canvas, size, scale);
    _paintWordmark(canvas, t);
    canvas.restore();

    if (goo) canvas.restore();

    final r = math.max(0.0, _discR * _outBack(_clamp((t - 2350) / 850)));
    if (r > 0) {
      canvas.save();
      _camera(canvas, size, scale);
      _paintLogo(canvas, t, r);
      canvas.restore();
    }

    if (fade > 0) canvas.restore();
  }

  void _camera(Canvas canvas, Size size, double scale) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-_cx, -_cy);
  }

  // --- Wordmark -------------------------------------------------------------

  void _paintWordmark(Canvas canvas, double t) {
    for (var i = 0; i < _letters.length; i++) {
      final l = _letters[i];
      final a = _clamp((t - 100 - i * 70) / 550);
      if (a <= 0) continue;
      final oy = 70 * (1 - _outCubic(a));
      final opacity = _clamp(a * 1.6);
      final raw = _clamp((t - 1450 - l.delay) / 750);
      final m = _inOutCubic(raw);

      if (opacity < 1) {
        canvas.saveLayer(
          null,
          Paint()..color = Color.fromRGBO(0, 0, 0, opacity),
        );
      }
      canvas.save();

      if (l.kind == _Kind.d || l.kind == _Kind.g || l.kind == _Kind.p) {
        canvas.translate(_lerp(l.x, _cx, m), _cy + oy);
        canvas.scale(_s);
        _ring(canvas, DgputtColors.yellow);
        switch (l.kind) {
          case _Kind.d:
            _dStem(canvas, DgputtColors.yellow, 500 * (1 - m));
          case _Kind.g:
            _gTail(canvas, DgputtColors.yellow);
          case _Kind.p:
            _pStem(canvas, DgputtColors.yellow);
          default:
            break;
        }
      } else {
        final sc = 1 - raw * raw * raw;
        if (sc > 0.01) {
          canvas.translate(_lerp(l.x, _cx, m), _lerp(l.y, _cy, m) + oy);
          canvas.scale(sc);
          canvas.translate(-l.x, -l.y);
          final fill = Paint()..color = DgputtColors.yellow;
          if (l.kind == _Kind.u) {
            for (final p in _Glyphs.u) {
              canvas.drawPath(p, fill);
            }
          } else {
            final g = l.kind == _Kind.t1 ? _Glyphs.t1 : _Glyphs.t2;
            canvas.drawPath(g.stem, fill);
            canvas.drawPath(
              g.hook,
              Paint()
                ..color = DgputtColors.yellow
                ..style = PaintingStyle.stroke
                ..strokeWidth = 95.2111
                ..strokeCap = StrokeCap.square,
            );
            canvas.drawPath(g.bar, fill);
          }
        }
      }

      canvas.restore();
      if (opacity < 1) canvas.restore();
    }
  }

  // --- Logo -------------------------------------------------------------------

  void _paintLogo(Canvas canvas, double t, double r) {
    final g = _glitchAt(t);
    _logoLayer(canvas, r, g);
    if (g == null) return;

    final bg = Paint()..color = background;
    for (final (y, h, sx) in g.slices) {
      final band = Rect.fromLTWH(_cx - 490, y, 980, h);
      canvas.drawRect(band, bg);
      canvas.save();
      canvas.clipRect(band);
      canvas.translate(sx, 0);
      _logoLayer(canvas, r, g);
      canvas.restore();
    }
  }

  void _logoLayer(Canvas canvas, double r, _Glitch? g) {
    const c = Offset(_cx, _cy);
    canvas.drawCircle(c, r, Paint()..color = DgputtColors.yellow);
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    if (g != null) {
      _mark(canvas, DgputtColors.blue, g.bx + g.jx, g.by);
      _mark(canvas, DgputtColors.purple, g.px + g.jx, g.py);
      _mark(canvas, g.main, g.jx, 0);
    } else {
      _mark(canvas, DgputtColors.dark, 0, 0);
    }
    canvas.restore();
  }

  void _mark(Canvas canvas, Color color, double dx, double dy) {
    canvas.save();
    canvas.translate(_cx + dx, _cy + dy);
    canvas.scale(_s);
    _ring(canvas, color);
    _dStem(canvas, color, 0);
    _gTail(canvas, color);
    _pStem(canvas, color);
    canvas.restore();
  }

  // --- Mark parts, in logo units (Frame 1.svg minus 1079) ---------------------

  static void _ring(Canvas canvas, Color c) => canvas.drawCircle(
    Offset.zero,
    375,
    Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 250,
  );

  /// d ascender. [bottom] is 500 in the wordmark, 0 in the merged logo.
  static void _dStem(Canvas canvas, Color c, double bottom) {
    final p = Path()
      ..moveTo(501, -750)
      ..arcToPoint(
        const Offset(251, -750),
        radius: const Radius.circular(125),
        clockwise: false,
      )
      ..lineTo(251, bottom)
      ..lineTo(501, bottom)
      ..close();
    canvas.drawPath(p, Paint()..color = c);
  }

  static void _gTail(Canvas canvas, Color c) {
    final p = Path()
      ..moveTo(376, 125)
      ..lineTo(376, 467.64)
      ..cubicTo(376, 467.64, 376, 750, 0, 750);
    canvas.drawPath(
      p,
      Paint()
        ..color = c
        ..style = PaintingStyle.stroke
        ..strokeWidth = 250
        ..strokeCap = StrokeCap.square,
    );
  }

  static void _pStem(Canvas canvas, Color c) {
    final p = Path()
      ..moveTo(-500, 0)
      ..lineTo(-500, 750)
      ..arcToPoint(
        const Offset(-250, 750),
        radius: const Radius.circular(125),
        clockwise: false,
      )
      ..lineTo(-250, 0)
      ..close();
    canvas.drawPath(p, Paint()..color = c);
  }

  @override
  bool shouldRepaint(_DgputtPainter old) =>
      old.animation != animation ||
      old.background != background ||
      old.repeat != repeat;
}

// ---------------------------------------------------------------------------
// Letters

enum _Kind { d, g, p, u, t1, t2 }

class _Letter {
  const _Letter(this.kind, this.x, this.y, this.delay);
  final _Kind kind;

  /// Bowl centre for d/g/p, glyph centre for u/t/t (wordmark coordinates).
  final double x, y;

  /// Merge start offset in ms.
  final double delay;
}

const _letters = <_Letter>[
  _Letter(_Kind.d, 190, 333, 90),
  _Letter(_Kind.g, 587.03, 333, 170),
  _Letter(_Kind.p, 1003.1, 333, 130),
  _Letter(_Kind.u, 1421.2, 332.75, 40),
  _Letter(_Kind.t1, 1752, 250, 20),
  _Letter(_Kind.t2, 1997, 250, 0),
];

/// u and t outlines straight from dgputt.svg.
class _Glyphs {
  static final List<Path> u = [
    _svgPath(
      'M1326.8 189.614C1326.8 163.206 1305.39 141.798 1278.98 141.798C1252.57 141.798 1231.16 163.206 1231.16 189.614H1278.98H1326.8ZM1231.16 285.881V333.698H1326.8V285.881H1278.98H1231.16ZM1278.98 189.614H1231.16V285.881H1278.98H1326.8V189.614H1278.98Z',
    ),
    _svgPath(
      'M1610.88 189.614C1610.88 163.206 1589.48 141.798 1563.07 141.798C1536.66 141.798 1515.25 163.206 1515.25 189.614H1563.07H1610.88ZM1515.25 285.881V333.698H1610.88V285.881H1563.07H1515.25ZM1563.07 189.614H1515.25V285.881H1563.07H1610.88V189.614H1563.07Z',
    ),
    _svgPath(
      'M1611.2 332.748C1611.2 357.699 1606.29 382.406 1596.74 405.458C1587.19 428.509 1573.19 449.455 1555.55 467.098C1537.91 484.741 1516.96 498.736 1493.91 508.285C1470.86 517.833 1446.15 522.748 1421.2 522.748C1396.25 522.748 1371.54 517.833 1348.49 508.285C1325.44 498.736 1304.49 484.741 1286.85 467.098C1269.21 449.455 1255.21 428.509 1245.66 405.458C1236.11 382.406 1231.2 357.699 1231.2 332.748H1326.76C1326.76 345.15 1329.2 357.431 1333.95 368.889C1338.69 380.347 1345.65 390.759 1354.42 399.528C1363.19 408.298 1373.6 415.255 1385.06 420.001C1396.52 424.747 1408.8 427.19 1421.2 427.19C1433.6 427.19 1445.88 424.747 1457.34 420.001C1468.8 415.255 1479.21 408.298 1487.98 399.528C1496.75 390.759 1503.71 380.347 1508.45 368.889C1513.2 357.431 1515.64 345.15 1515.64 332.748H1611.2Z',
    ),
    _svgPath(
      'M1515.25 477.017C1515.18 503.425 1536.53 524.892 1562.94 524.964C1589.34 525.036 1610.81 503.687 1610.88 477.279L1563.07 477.148L1515.25 477.017ZM1611.15 381.012L1611.28 333.196L1515.65 332.934L1515.51 380.75L1563.33 380.881L1611.15 381.012ZM1563.07 477.148L1610.88 477.279L1611.15 381.012L1563.33 380.881L1515.51 380.75L1515.25 477.017L1563.07 477.148Z',
    ),
  ];

  static final t1 = (
    stem: _svgPath(
      'M1746.35 47.7478C1746.35 21.3774 1724.97 0 1698.6 0C1672.23 0 1650.85 21.3774 1650.85 47.7478H1698.6H1746.35ZM1650.85 189.614V237.362H1746.35V189.614H1698.6H1650.85ZM1698.6 47.7478H1650.85V189.614H1698.6H1746.35V47.7478H1698.6Z',
    ),
    hook: _svgPath(
      'M1698.6 237.748V380.798C1698.6 380.798 1698.6 498.681 1807.53 498.681',
    ),
    bar: _svgPath(
      'M1807.53 243.765C1833.94 243.765 1855.35 222.356 1855.35 195.948C1855.35 169.539 1833.94 148.131 1807.53 148.131V195.948V243.765ZM1698.6 148.131L1650.78 148.131V243.765L1698.6 243.765V195.948V148.131ZM1807.53 195.948V148.131H1698.6V195.948V243.765H1807.53V195.948Z',
    ),
  );

  static final t2 = (
    stem: _svgPath(
      'M1990.81 47.7478C1990.81 21.3774 1969.44 0 1943.07 0C1916.7 0 1895.32 21.3774 1895.32 47.7478H1943.07H1990.81ZM1895.32 189.614V237.362H1990.81V189.614H1943.07H1895.32ZM1943.07 47.7478H1895.32V189.614H1943.07H1990.81V47.7478H1943.07Z',
    ),
    hook: _svgPath(
      'M1943.07 237.748V380.798C1943.07 380.798 1943.07 498.681 2052 498.681',
    ),
    bar: _svgPath(
      'M2052 243.765C2078.41 243.765 2099.82 222.356 2099.82 195.948C2099.82 169.539 2078.41 148.131 2052 148.131V195.948V243.765ZM1943.07 148.131L1895.25 148.131V243.765L1943.07 243.765V195.948V148.131ZM2052 195.948V148.131H1943.07V195.948V243.765H2052V195.948Z',
    ),
  );
}

/// Minimal parser for absolute M/L/H/V/C/Z path data (all dgputt.svg needs).
Path _svgPath(String d) {
  final tokens = RegExp(r'[MLHVCZ]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
      .allMatches(d)
      .map((m) => m.group(0)!)
      .toList();
  final path = Path();
  var i = 0;
  var cmd = 'M';
  double x = 0, y = 0;
  double n() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (RegExp(r'^[A-Z]$').hasMatch(tokens[i])) cmd = tokens[i++];
    switch (cmd) {
      case 'M':
        x = n();
        y = n();
        path.moveTo(x, y);
        cmd = 'L';
      case 'L':
        x = n();
        y = n();
        path.lineTo(x, y);
      case 'H':
        x = n();
        path.lineTo(x, y);
      case 'V':
        y = n();
        path.lineTo(x, y);
      case 'C':
        final x1 = n(), y1 = n(), x2 = n(), y2 = n();
        x = n();
        y = n();
        path.cubicTo(x1, y1, x2, y2, x, y);
      case 'Z':
        path.close();
      default:
        throw FormatException('Unsupported path command $cmd');
    }
  }
  return path;
}

// ---------------------------------------------------------------------------
// Glitch

class _Glitch {
  _Glitch({
    required this.jx,
    required this.bx,
    required this.by,
    required this.px,
    required this.py,
    required this.main,
    required this.slices,
  });

  final double jx, bx, by, px, py;
  final Color main;

  /// (y, height, x shift) in wordmark units.
  final List<(double, double, double)> slices;
}

/// Deterministic, so every run looks the same and it can be scrubbed.
_Glitch? _glitchAt(double t) {
  final active = _Timeline.bursts.any((b) => t >= b.$1 && t < b.$1 + b.$2);
  if (!active) return null;

  final f = (t / 45).floor();
  double r(int i) => _rnd(f * 7.31 + i * 1.7);

  final jx = r(5) < .35 ? (r(6) - .5) * 16 : 0.0;
  final c = r(4);
  final main = c < .5
      ? DgputtColors.dark
      : c < .75
      ? DgputtColors.purple
      : DgputtColors.blue;

  const top = _DgputtPainter._cy - _DgputtPainter._discR;
  const span = _DgputtPainter._discR * 2;
  final count = (r(7) * 3.3).floor();
  final slices = <(double, double, double)>[
    for (var j = 0; j < count; j++)
      (
        top + r(8 + j * 3) * span,
        10 + r(9 + j * 3) * 70,
        (r(10 + j * 3) - .5) * 100,
      ),
  ];

  return _Glitch(
    jx: jx,
    bx: -(5 + r(1) * 20),
    by: (r(3) - .5) * 8,
    px: 5 + r(2) * 20,
    py: (r(13) - .5) * 8,
    main: main,
    slices: slices,
  );
}

// ---------------------------------------------------------------------------
// Easing

double _clamp(double x) => x < 0 ? 0.0 : (x > 1 ? 1.0 : x);
double _lerp(double a, double b, double t) => a + (b - a) * t;
double _outCubic(double t) => 1 - math.pow(1 - t, 3).toDouble();
double _inOutCubic(double t) =>
    t < .5 ? 4 * t * t * t : 1 - math.pow(-2 * t + 2, 3).toDouble() / 2;
double _outBack(double t) {
  const c = 1.25;
  return (1 + (c + 1) * math.pow(t - 1, 3) + c * math.pow(t - 1, 2)).toDouble();
}

double _rnd(double n) {
  final x = math.sin(n * 127.1 + 311.7) * 43758.5453;
  return x - x.floorToDouble();
}
