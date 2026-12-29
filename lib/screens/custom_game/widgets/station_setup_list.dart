import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';
import 'package:material_ui/material_ui.dart';

/// The stations of a player's own game while it is set up: one card with a
/// line per station, which can be dragged into another order, and a line that
/// adds one.
class StationSetupList extends StatefulWidget {
  const StationSetupList({
    super.key,
    required this.count,
    required this.rowOf,
    required this.onMove,
    this.onAdd,
  });

  final int count;

  /// The [StationSetupRow] of a station. Needs a key.
  final Widget Function(int index) rowOf;

  final void Function(int from, int to) onMove;

  /// Adds a station, or null when there can't be more.
  final VoidCallback? onAdd;

  @override
  State<StationSetupList> createState() => _StationSetupListState();
}

class _StationSetupListState extends State<StationSetupList> {
  EdgeDraggingAutoScroller? _scroller;
  bool _dragging = false;

  /// How close to the edge of the screen a drag scrolls the page.
  static const double _scrollZone = 100;

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  /// The list is as high as its stations, so it is the page that scrolls.
  void _scrollAtEdge(PointerMoveEvent event) {
    final page = Scrollable.maybeOf(context);
    if (!_dragging || page == null) return;
    final scroller = _scroller ??= EdgeDraggingAutoScroller(
      page,
      velocityScalar: 30,
    );
    scroller.startAutoScrollIfNecessary(
      Rect.fromCenter(center: event.position, width: 1, height: _scrollZone),
    );
  }

  @override
  Widget build(BuildContext context) {
    final add = widget.onAdd;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Listener(
            onPointerMove: _scrollAtEdge,
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: widget.count,
              onReorderStart: (_) => _dragging = true,
              onReorderEnd: (_) {
                _dragging = false;
                _scroller?.stopAutoScroll();
              },
              onReorderItem: widget.onMove,
              itemBuilder: (context, index) => widget.rowOf(index),
            ),
          ),
          if (add != null)
            InkWell(
              onTap: add,
              child: SizedBox(
                height: StationSetupRow.height,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, color: context.appColors.ctaPrimary),
                    const HorizontalGap.small(),
                    AppText.body(
                      'Add station',
                      color: context.appColors.ctaPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A station in a [StationSetupList]. A tap opens [fields] below the line.
class StationSetupRow extends StatelessWidget {
  const StationSetupRow({
    super.key,
    required this.index,
    required this.distance,
    required this.details,
    required this.open,
    required this.onTap,
    required this.fields,
    this.canMove = false,
    this.onRemove,
  });

  final int index;
  final String distance;

  /// The putts, and what else sets it apart.
  final String details;

  /// Whether [fields] show.
  final bool open;
  final VoidCallback onTap;
  final Widget fields;

  /// Whether the station can be dragged to another place.
  final bool canMove;

  /// Removes the station, or null when it can't be removed.
  final VoidCallback? onRemove;

  static const double height = 48;

  /// Lines the putts up behind the short distances.
  static const double _distanceWidth = 56;

  /// Letters in a set distance, such as '16ft'. A random or chosen one is
  /// described in words, which need the smaller text to fit.
  static const int _shortDistance = 7;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: open
            ? Border.all(color: colors.ctaPrimary)
            : Border(bottom: BorderSide(color: colors.textMuted.withAlpha(60))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'Station ${index + 1}',
            expanded: open,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: height),
                child: Row(
                  children: [
                    if (canMove)
                      ReorderableDragStartListener(
                        index: index,
                        child: SizedBox(
                          width: height,
                          height: height,
                          child: Icon(
                            Icons.drag_indicator,
                            color: colors.textMuted,
                            semanticLabel: 'Move station ${index + 1}',
                          ),
                        ),
                      )
                    else
                      const HorizontalGap.medium(),
                    Expanded(child: _text(colors.textMuted)),
                    if (onRemove == null) ...[
                      Icon(
                        open ? Icons.expand_less : Icons.expand_more,
                        color: colors.textMuted,
                      ),
                      const HorizontalGap.medium(),
                    ] else
                      IconButton(
                        tooltip: 'Remove station ${index + 1}',
                        icon: Icon(Icons.close, color: colors.textMuted),
                        onPressed: onRemove,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (open) ...[
            Divider(height: 1, color: colors.textMuted.withAlpha(60)),
            fields,
          ],
        ],
      ),
    );
  }

  /// On one line, or with the details below a distance in words.
  Widget _text(Color muted) => distance.length > _shortDistance
      ? Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppText.body(distance, fontWeight: FontWeight.bold),
            AppText.bodySmall(details, color: muted),
          ],
        )
      : Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: _distanceWidth),
              child: AppText.heading2(distance, maxLines: 1),
            ),
            const HorizontalGap.small(),
            Expanded(child: AppText.body(details, color: muted)),
          ],
        );
}
