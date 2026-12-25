import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// One line in a [StationList].
typedef StationRow = ({
  int number,
  String distance,

  /// Text at the end of the line: a result, or the station's points.
  String note,
  bool done,
});

/// The stations as a list, with the one being putted at marked and kept in
/// view. For ways to play where the order or each station's result matters.
class StationList extends StatefulWidget {
  const StationList({super.key, required this.rows, required this.current});

  final List<StationRow> rows;

  /// Index in [rows] of the station being putted at.
  final int current;

  @override
  State<StationList> createState() => _StationListState();
}

class _StationListState extends State<StationList> {
  final GlobalKey _current = GlobalKey();

  @override
  void initState() {
    super.initState();
    _show();
  }

  @override
  void didUpdateWidget(StationList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.current != widget.current) _show();
  }

  void _show() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final row = _current.currentContext;
    if (row == null) return;
    Scrollable.ensureVisible(
      row,
      alignment: 0.5,
      duration: context.appSpacing.animationDuration,
    );
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dimensions = context.appDimensions;
    return Column(
      children: [
        for (final (i, row) in widget.rows.indexed)
          Builder(
            key: i == widget.current ? _current : null,
            builder: (context) {
              final now = i == widget.current;
              final color = now ? colors.onPrimary : colors.textPrimary;
              return Container(
                margin: EdgeInsets.only(bottom: context.appSpacing.verticalXs),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: now
                      ? colors.primary
                      : row.done
                      ? colors.success.withValues(alpha: 0.15)
                      : colors.surface,
                  borderRadius: BorderRadius.circular(dimensions.radiusCard),
                ),
                child: Row(
                  children: [
                    Icon(
                      now
                          ? Icons.person_pin_circle
                          : row.done
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      color: now
                          ? color
                          : row.done
                          ? colors.success
                          : colors.textMuted,
                    ),
                    const HorizontalGap.small(),
                    Expanded(
                      child: AppText.body(
                        'Station ${row.number}',
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (row.note.isNotEmpty) ...[
                      AppText.bodySmall(row.note, color: color),
                      const HorizontalGap.medium(),
                    ],
                    AppText.body(row.distance, color: color),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
