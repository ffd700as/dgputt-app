import 'package:dgputt/models/round/course.dart';
import 'package:dgputt/models/round/course_layout.dart';
import 'package:dgputt/models/round/round.dart';
import 'package:dgputt/models/round/basket_point.dart';
import 'package:dgputt/providers/round/round_provider.dart';
import 'package:dgputt/providers/aim_point_provider.dart';
import 'package:dgputt/providers/setting_provider.dart';
import 'package:dgputt/screens/round/views/round_page_view/components/round_chip.dart';

import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/components/hitpoint_picker_section.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:dgputt/design_system/app_button.dart';

class HolePage extends StatefulWidget {
  final int holeNumber;
  final int totalHoles;
  final List<RoundPutt> existingPutts;
  final PuttFor? existingScore;
  final RoundProvider roundProvider;
  final List<String> dst;
  final Course? course;
  final CourseLayout? layout;
  final PageController pageController;
  final void Function(int hole, bool isDirty) onDirty;
  final Future<void> Function(int targetHole) onNavigate;

  const HolePage({
    super.key,
    required this.holeNumber,
    required this.totalHoles,
    required this.existingPutts,
    this.existingScore,
    required this.roundProvider,
    required this.dst,
    this.course,
    this.layout,
    required this.pageController,
    required this.onDirty,
    required this.onNavigate,
  });

  @override
  State<HolePage> createState() => HolePageState();
}

class HolePageState extends State<HolePage>
    with AutomaticKeepAliveClientMixin<HolePage>, TickerProviderStateMixin {
  int _numPutts = 1;
  List<_LocalPuttState> _putts = [];
  PuttFor? _throwInScore;
  bool _saving = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();

    _throwInScore = widget.existingScore;
    if (widget.existingPutts.isNotEmpty) {
      _numPutts = widget.existingPutts.length;
    } else if (widget.existingScore != null) {
      _numPutts = 0;
    }
    _initLocalPutts();
  }

  void _initLocalPutts() {
    final initialExpanded =
        widget.existingPutts.isEmpty && widget.existingScore == null;
    if (widget.existingPutts.isNotEmpty) {
      _putts = widget.existingPutts.map((rp) {
        return _LocalPuttState(
          distanceIndex: rp.dstIndex,
          isHit: rp.hit,
          stance: rp.stance,
          style: rp.style,
          hitPoint: rp.hitPoint,
          missPoint: rp.missPoint,
          hitOffset: (rp.hitX != null && rp.hitY != null)
              ? Offset(rp.hitX!, rp.hitY!)
              : null,
          missOffset: (rp.missX != null && rp.missY != null)
              ? Offset(rp.missX!, rp.missY!)
              : null,
          wind: rp.wind,
          elevation: rp.elevation,
          tension: rp.tension,
          obstacle: rp.obstacle,
          footing: rp.footing,
          puttFor: rp.puttFor,
          expanded: initialExpanded,
        );
      }).toList();
      _numPutts = _putts.length;
    } else {
      _putts = List.generate(_numPutts, (i) {
        return _LocalPuttState(
          distanceIndex: 2,
          isHit: (i == _numPutts - 1),
          puttFor: (i == 0 ? PuttFor.birdie : PuttFor.par),
          expanded: initialExpanded,
        );
      });
    }
    _applyPuttForSequence();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final holeNumber = widget.holeNumber;
    return Container(
      padding: const EdgeInsets.only(top: 8, bottom: 24, left: 4, right: 4),
      decoration: BoxDecoration(
        color: context.appColors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Column(
        children: [
          _buildHoleHeader(context),
          if (widget.layout != null)
            AppText.body(
              'Par ${widget.layout!.holes[holeNumber]?.par ?? 3}',
              fontWeight: FontWeight.bold,
            ),
          AppText.bodySmall('How many putts?'),
          _buildPuttsSelector(),
          if (_numPutts == 0) _buildThrowInSection(),
          if (_numPutts > 0)
            Expanded(
              child: SingleChildScrollView(
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  child: Column(
                    children: [
                      for (var i = 0; i < _numPutts; i++)
                        _buildPuttExpansion(i),
                    ],
                  ),
                ),
              ),
            ),
          const VerticalGap.small(),
          _saving
              ? SizedBox(
                  width: context.appView.logicalWidth * 0.8,
                  child: AppButton.primary(
                    label: '',
                    onPressed: null,
                    isLoading: true,
                  ),
                )
              : SizedBox(
                  width: context.appView.logicalWidth * 0.8,
                  child: AppButton.primary(
                    label: 'Save and continue',
                    onPressed: (saveHolePutts) as void Function()?,
                    icon: Icons.check,
                    isLoading: false,
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildHoleHeader(BuildContext context) {
    return SizedBox(
      height: 30,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AppText.heading2('Basket ${widget.holeNumber}'),
          if (widget.holeNumber > 1)
            Positioned(
              left: 0,
              child: TextButton(
                onPressed: () {
                  widget.onNavigate(widget.holeNumber - 1);
                },
                child: Row(
                  children: [
                    Icon(
                      Icons.arrow_back_ios,
                      color: context.appColors.secondary,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
            ),
          Positioned(
            right: 0,
            child: TextButton(
              onPressed: () {
                final nextHole = widget.holeNumber < widget.totalHoles
                    ? widget.holeNumber + 1
                    : 1;
                widget.onNavigate(nextHole);
              },
              child: Row(
                children: [
                  const SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_ios,
                    color: context.appColors.secondary,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPuttsSelector() {
    const maxPutts = 10;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          style: IconButton.styleFrom(
            foregroundColor: context.appColors.secondary,
          ),
          icon: const Icon(Icons.remove),
          onPressed: _numPutts > 0
              ? () {
                  setState(() {
                    _numPutts--;
                    _rebuildPuttsState();
                  });
                  widget.onDirty(widget.holeNumber, true);
                }
              : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0),
          child: Text(
            '$_numPutts',
            style: context.appText.heading2.copyWith(
              color: context.gameColors.roundHighlight,
            ),
          ),
        ),
        IconButton(
          style: IconButton.styleFrom(
            foregroundColor: context.appColors.secondary,
          ),
          icon: const Icon(Icons.add),
          onPressed: _numPutts < maxPutts
              ? () {
                  setState(() {
                    _numPutts++;
                    _rebuildPuttsState();
                  });
                  widget.onDirty(widget.holeNumber, true);
                }
              : null,
        ),
      ],
    );
  }

  void _rebuildPuttsState() {
    final old = List<_LocalPuttState>.from(_putts);
    _putts = List.generate(_numPutts, (i) {
      if (i < old.length) {
        return old[i]
          ..isHit = (i == _numPutts - 1)
          ..expanded = old[i].expanded;
      }
      return _LocalPuttState(
        distanceIndex: i == 0 ? 2 : 0,
        isHit: i == _numPutts - 1,
        puttFor: i == 0 ? PuttFor.birdie : PuttFor.par,
        expanded: true,
      );
    });
    _applyPuttForSequence();
    if (_numPutts > 0) {
      _throwInScore = null;
    }
  }

  void _applyPuttForSequenceFrom(int startIdx) {
    if (_putts.isEmpty) return;
    final par = widget.layout?.holes[widget.holeNumber]?.par ?? 3;
    final opts = validPuttFors(par);
    for (int i = startIdx + 1; i < _putts.length; i++) {
      final prev = _putts[i - 1].puttFor;
      var idx = opts.indexOf(prev) + 1;
      if (idx >= opts.length) idx = opts.length - 1;
      _putts[i].puttFor = opts[idx];
    }
  }

  void _applyPuttForSequence() {
    _applyPuttForSequenceFrom(0);
  }

  Widget _buildPuttExpansion(int i) {
    final putt = _putts[i];
    final isLast = (i == _numPutts - 1);
    putt.isHit = isLast;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8.0)),
          margin: const EdgeInsets.only(bottom: 8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8.0),
            child: ExpansionTile(
              key: const ValueKey('expansion-\$i-\${putt.expanded}'),
              childrenPadding: EdgeInsets.zero,
              initiallyExpanded: putt.expanded,
              onExpansionChanged: (val) => setState(() => putt.expanded = val),
              collapsedBackgroundColor: putt.isHit
                  ? context.appColors.success.withValues(alpha: 0.05)
                  : context.gameColors.stormputt.withValues(alpha: 0.1),
              backgroundColor: putt.isHit
                  ? context.appColors.success.withValues(alpha: 0.05)
                  : context.gameColors.stormputt.withValues(alpha: 0.1),
              title: AppText.body(
                putt.distanceIndex == 0
                    ? '${widget.dst[putt.distanceIndex]} for ${putt.puttFor.label.toLowerCase()}'
                    : 'Putt for ${putt.puttFor.label.toLowerCase()} from ${widget.dst[putt.distanceIndex]}',
                key: ValueKey('${putt.distanceIndex}-${putt.puttFor}'),
                overflow: TextOverflow.ellipsis,
                fontWeight: FontWeight.bold,
              ),
              children: [
                _buildDistanceAndPuttRow(i, putt),
                if (_hasDetails(putt)) ...[
                  AppText.bodySmall(
                    'Putt details',
                    fontWeight: FontWeight.bold,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16.0,
                      vertical: 4,
                    ),
                    child: _buildPuttDetailsRow(putt),
                  ),
                ],
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: context.appColors.secondary,
                    textStyle: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  icon: const Icon(Icons.more_horiz, size: 16),
                  label: const Text('Add More Details'),
                  onPressed: putt.distanceIndex != 0
                      ? () => _showPuttDetailsBottomSheet(putt)
                      : null,
                ),
              ],
            ),
          ),
        ),
        // Badge in the top right corner
        Positioned(
          top: -8,
          right: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: putt.isHit
                  ? context.appColors.success
                  : context.gameColors.stormputt,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .08),
                  blurRadius: 2,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: AppText.bodySmall(
              putt.isHit ? 'HIT' : 'MISS',
              fontWeight: FontWeight.bold,
              color: context.appColors.onSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDistanceAndPuttRow(int idx, _LocalPuttState putt) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          children: [
            AppText.bodySmall('Distance', fontWeight: FontWeight.bold),
            _buildDistanceSelector(putt),
          ],
        ),
        Column(
          children: [
            AppText.bodySmall('Putt For', fontWeight: FontWeight.bold),
            _buildPuttForRow(idx, putt),
          ],
        ),
      ],
    );
  }

  Widget _buildDistanceSelector(_LocalPuttState putt) {
    return SizedBox(
      width: context.appView.logicalWidth * 0.4,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.remove, size: 20),
            onPressed: putt.distanceIndex > 0
                ? () {
                    setState(() => putt.distanceIndex--);
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
          Container(
            alignment: Alignment.center,
            width: context.appView.logicalWidth * 0.15,
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
            decoration: BoxDecoration(
              color: context.gameColors.stormputt.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4.0),
            ),
            child: AppText.bodySmall(
              widget.dst[putt.distanceIndex],
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.add, size: 20),
            onPressed: putt.distanceIndex < widget.dst.length - 1
                ? () {
                    setState(() => putt.distanceIndex++);
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildPuttForRow(int idx, _LocalPuttState putt) {
    final par = widget.layout?.holes[widget.holeNumber]?.par ?? 3;
    final options = validPuttFors(par);
    int pfIndex = options.indexOf(putt.puttFor);
    if (pfIndex == -1) {
      pfIndex = 0;
      putt.puttFor = options[0];
    }
    return SizedBox(
      width: context.appView.logicalWidth * 0.55,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.remove, size: 20),
            onPressed: pfIndex > 0
                ? () {
                    setState(() {
                      putt.puttFor = options[pfIndex - 1];
                      _applyPuttForSequenceFrom(idx);
                    });
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
          Container(
            alignment: Alignment.center,
            width: context.appView.logicalWidth * 0.3,
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
            decoration: BoxDecoration(
              color: context.gameColors.stormputt.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4.0),
            ),
            child: AppText.bodySmall(
              putt.puttFor.labelWithPar(par),
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.add, size: 20),
            onPressed: pfIndex < options.length - 1
                ? () {
                    setState(() {
                      putt.puttFor = options[pfIndex + 1];
                      _applyPuttForSequenceFrom(idx);
                    });
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  bool _hasDetails(_LocalPuttState putt) {
    return putt.stance != null ||
        putt.style != null ||
        putt.wind != null ||
        putt.elevation != null ||
        putt.tension != null ||
        putt.obstacle != null ||
        putt.footing != null ||
        putt.hitPoint != null ||
        putt.missPoint != null;
  }

  Widget _buildPuttDetailsRow(_LocalPuttState putt) {
    final details = <Widget>[];
    if (putt.hitPoint != null || putt.missPoint != null) {
      details.add(
        _buildDetailCard(
          putt.hitPoint != null ? Icons.radio_button_checked : Icons.close,
          putt.hitPoint != null ? 'Hitpoint' : 'Misspoint',
        ),
      );
    }
    if (putt.stance != null) {
      details.add(_buildDetailCard(putt.stance!.icon, putt.stance!.label));
    }
    if (putt.style != null) {
      details.add(_buildDetailCard(putt.style!.icon, putt.style!.label));
    }
    if (putt.wind != null) {
      details.add(_buildDetailCard(putt.wind!.icon, putt.wind!.label));
    }
    if (putt.elevation != null) {
      details.add(
        _buildDetailCard(putt.elevation!.icon, putt.elevation!.label),
      );
    }
    if (putt.tension != null) {
      details.add(_buildDetailCard(putt.tension!.icon, putt.tension!.label));
    }
    if (putt.obstacle != null) {
      details.add(_buildDetailCard(putt.obstacle!.icon, putt.obstacle!.label));
    }
    if (putt.footing != null) {
      details.add(_buildDetailCard(putt.footing!.icon, putt.footing!.label));
    }

    return SizedBox(
      height: 32,
      child: ListView(scrollDirection: Axis.horizontal, children: details),
    );
  }

  Widget _buildDetailCard(IconData icon, String label) {
    return Container(
      margin: const EdgeInsets.only(right: 4.0),
      padding: const EdgeInsets.symmetric(horizontal: 4.0),
      decoration: BoxDecoration(
        color: context.gameColors.stormputt.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(4.0),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: context.appColors.onBackground),
          const HorizontalGap.tiny(),
          AppText.bodySmall(label, fontWeight: FontWeight.bold),
        ],
      ),
    );
  }

  void _showPuttDetailsBottomSheet(_LocalPuttState putt) {
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (putt.stance == null && settings.defaultStance != null) {
      setState(() {
        putt.stance = settings.defaultStance;
        widget.onDirty(widget.holeNumber, true);
      });
    }
    if (putt.style == null && settings.defaultStyle != null) {
      setState(() {
        putt.style = settings.defaultStyle;
        widget.onDirty(widget.holeNumber, true);
      });
    }
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Putt Details',
      height: 0.94,
      content: [
        StatefulBuilder(
          builder: (ctx, setModalState) {
            final settings = Provider.of<SettingsProvider>(context);
            final aimPoint = Provider.of<AimPointProvider>(context).aimPoint;

            Widget buildStance() {
              const stances = Stance.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(stances.length, (idx) {
                  final selected = (putt.stance == stances[idx]);
                  return Tooltip(
                    message: stances[idx].tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.stance = stances[idx]);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: stances[idx].label,
                      icon: stances[idx].icon,
                    ),
                  );
                }),
              );
            }

            Widget buildStyle() {
              const styles = Style.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(styles.length, (idx) {
                  final selected = (putt.style == styles[idx]);
                  return Tooltip(
                    message: styles[idx].tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.style = styles[idx]);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: styles[idx].label,
                      icon: styles[idx].icon,
                    ),
                  );
                }),
              );
            }

            Widget buildWind() {
              const winds = WindDirection.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(winds.length, (idx) {
                  final selected = (putt.wind == winds[idx]);
                  return Tooltip(
                    message: winds[idx].tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.wind = winds[idx]);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: winds[idx].label,
                      icon: winds[idx].icon,
                    ),
                  );
                }),
              );
            }

            Widget buildElevation() {
              const elevations = Elevation.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(elevations.length, (idx) {
                  final selected = (putt.elevation == elevations[idx]);
                  return Tooltip(
                    message: elevations[idx].tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.elevation = elevations[idx]);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: elevations[idx].label,
                      icon: elevations[idx].icon,
                    ),
                  );
                }),
              );
            }

            Widget buildTension() {
              const levels = TensionLevel.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(levels.length, (idx) {
                  final level = levels[idx];
                  final selected = putt.tension == level;
                  return Tooltip(
                    message: level.tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.tension = level);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: level.label,
                      icon: level.icon,
                    ),
                  );
                }),
              );
            }

            Widget buildObstacles() {
              const obs = Obstacle.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(obs.length, (idx) {
                  final ob = obs[idx];
                  final selected = putt.obstacle == ob;
                  return Tooltip(
                    message: ob.tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.obstacle = ob);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: ob.label,
                      icon: ob.icon,
                    ),
                  );
                }),
              );
            }

            Widget buildFooting() {
              const foots = Footing.values;
              return Wrap(
                spacing: 4.0,
                children: List.generate(foots.length, (idx) {
                  final f = foots[idx];
                  final selected = putt.footing == f;
                  return Tooltip(
                    message: f.tooltip,
                    child: RoundChip(
                      selected: selected,
                      onSelected: (yes) {
                        setState(() => putt.footing = f);
                        widget.onDirty(widget.holeNumber, true);
                        setModalState(() {});
                      },
                      label: f.label,
                      icon: f.icon,
                    ),
                  );
                }),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                HitpointPickerSection(
                  isHit: putt.isHit,
                  selected: putt.isHit ? putt.hitOffset : putt.missOffset,
                  aimPoint: aimPoint,
                  onSelected: (result) {
                    setState(() {
                      if (putt.isHit) {
                        putt.missPoint = null;
                        putt.missOffset = null;
                        putt.hitOffset = result.offset;
                        putt.hitPoint = result.point;
                      } else {
                        putt.hitPoint = null;
                        putt.hitOffset = null;
                        putt.missOffset = result.offset;
                        putt.missPoint = result.point;
                      }
                      widget.onDirty(widget.holeNumber, true);
                    });
                    setModalState(() {});
                  },
                  onCleared: () {
                    setState(() {
                      putt.hitPoint = null;
                      putt.missPoint = null;
                      putt.hitOffset = null;
                      putt.missOffset = null;
                      widget.onDirty(widget.holeNumber, true);
                    });
                    setModalState(() {});
                  },
                ),
                if (settings.showTension) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Tension', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.tension = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear tension choice',
                      ),
                    ],
                  ),
                  buildTension(),
                ],
                if (settings.showStance) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Stance', fontWeight: FontWeight.bold),
                      IconButton(
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.stance = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear stance choice',
                      ),
                    ],
                  ),
                  buildStance(),
                ],
                if (settings.showStyle) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Style', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.style = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear style choice',
                      ),
                    ],
                  ),
                  buildStyle(),
                ],
                if (settings.showWind) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Wind', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.wind = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear wind choice',
                      ),
                    ],
                  ),
                  buildWind(),
                ],
                if (settings.showElevation) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Elevation', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.elevation = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear elevation choice',
                      ),
                    ],
                  ),
                  buildElevation(),
                ],
                if (settings.showObstacles) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Obstacles', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.obstacle = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear obstacle choice',
                      ),
                    ],
                  ),
                  buildObstacles(),
                ],
                if (settings.showFooting) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText.body('Footing', fontWeight: FontWeight.bold),
                      IconButton(
                        splashRadius: 16,
                        iconSize: 16,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            putt.footing = null;
                            widget.onDirty(widget.holeNumber, true);
                          });
                          setModalState(() {});
                        },
                        tooltip: 'Clear footing choice',
                      ),
                    ],
                  ),
                  buildFooting(),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildThrowInSection() {
    return Container(
      padding: const EdgeInsets.all(8.0),
      decoration: BoxDecoration(
        color: context.appColors.success.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(8.0),
      ),
      child: Column(
        children: [
          AppText.bodySmall('Throw in for: ', fontWeight: FontWeight.bold),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [_buildThrowInSelector()],
          ),
        ],
      ),
    );
  }

  Widget _buildThrowInSelector() {
    final par = widget.layout?.holes[widget.holeNumber]?.par ?? 3;
    final options = validPuttFors(par);
    int pfIndex = _throwInScore != null ? options.indexOf(_throwInScore!) : -1;
    if (pfIndex == -1) {
      pfIndex = 0;
      _throwInScore = options[0];
    }
    return SizedBox(
      width: context.appView.logicalWidth * 0.55,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.remove, size: 20),
            onPressed: pfIndex > 0
                ? () {
                    setState(() => _throwInScore = options[pfIndex - 1]);
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
          Container(
            alignment: Alignment.center,
            width: context.appView.logicalWidth * 0.3,
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
            decoration: BoxDecoration(
              color: context.gameColors.stormputt.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4.0),
            ),
            child: AppText.bodySmall(
              _throwInScore!.labelWithPar(par),
              fontWeight: FontWeight.bold,
            ),
          ),
          IconButton(
            style: IconButton.styleFrom(
              foregroundColor: context.appColors.secondary,
            ),
            icon: const Icon(Icons.add, size: 20),
            onPressed: pfIndex < options.length - 1
                ? () {
                    setState(() => _throwInScore = options[pfIndex + 1]);
                    widget.onDirty(widget.holeNumber, true);
                  }
                : null,
          ),
        ],
      ),
    );
  }

  Future<void> saveHolePutts({bool jumpNext = true}) async {
    final hole = widget.holeNumber;
    final rp = widget.roundProvider.currentRound;
    if (rp == null) return;
    setState(() => _saving = true);

    final newMap = Map<int, List<RoundPutt>>.from(rp.putts ?? {});
    newMap[hole] = _putts.map((local) {
      return RoundPutt(
        dstIndex: local.distanceIndex,
        courseHole: hole,
        hit: local.isHit,
        stance: local.stance,
        style: local.style,
        wind: local.wind,
        elevation: local.elevation,
        tension: local.tension,
        obstacle: local.obstacle,
        footing: local.footing,
        puttFor: local.puttFor,
        hitPoint: local.hitPoint,
        missPoint: local.missPoint,
        hitX: local.hitOffset?.dx,
        hitY: local.hitOffset?.dy,
        missX: local.missOffset?.dx,
        missY: local.missOffset?.dy,
      );
    }).toList();

    final newScores = Map<int, PuttFor>.from(rp.scores ?? {});
    if (_numPutts == 0 && _throwInScore != null) {
      newScores[hole] = _throwInScore!;
    } else {
      newScores.remove(hole);
    }

    int sumPutts = 0, sumHits = 0;
    newMap.forEach((_, list) {
      sumPutts += list.length;
      sumHits += list.where((p) => p.hit).length;
    });

    final updated = rp.copyWith(
      putts: newMap,
      scores: newScores,
      totalPutts: sumPutts,
      totalHits: sumHits,
    );

    await widget.roundProvider.updateCurrentRound(updated);
    widget.onDirty(widget.holeNumber, false); // ← clear dirty

    if (jumpNext) {
      await Future.delayed(const Duration(milliseconds: 200));
      setState(() {
        for (final p in _putts) {
          p.expanded = false;
        }
      });
      await Future.delayed(const Duration(milliseconds: 200));
      final nextHole = hole < widget.totalHoles ? hole + 1 : 1;
      await widget.onNavigate(nextHole);
    }
    setState(() => _saving = false);
  }
}

class _LocalPuttState {
  int distanceIndex;
  bool isHit;
  Stance? stance;
  Style? style;
  BasketPoint? hitPoint;
  BasketPoint? missPoint;
  Offset? hitOffset;
  Offset? missOffset;
  WindDirection? wind;
  Elevation? elevation;
  TensionLevel? tension;
  Obstacle? obstacle;
  Footing? footing;
  PuttFor puttFor;
  bool showOptional = false;
  bool expanded;

  _LocalPuttState({
    this.distanceIndex = 0,
    this.isHit = false,
    this.stance,
    this.style,
    this.hitPoint,
    this.missPoint,
    this.hitOffset,
    this.missOffset,
    this.wind,
    this.elevation,
    this.tension,
    this.obstacle,
    this.footing,
    required this.puttFor,
    this.expanded = false,
  });
}
