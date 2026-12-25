import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

/// Tiles in two columns that can be dragged into another order and removed.
class ReorderableTiles extends StatefulWidget {
  const ReorderableTiles({
    super.key,
    required this.aspectRatio,
    required this.ids,
    required this.nameOf,
    required this.tileOf,
    required this.onMove,
    required this.onMoved,
    required this.onRemove,
    this.onEdit,
    this.last,
  });

  final double aspectRatio;
  final List<String> ids;
  final String Function(String id) nameOf;
  final Widget Function(String id) tileOf;

  /// Called while dragging, each time [moved] should take the place of
  /// [target].
  final void Function(String moved, String target) onMove;

  /// Called when a move is done.
  final VoidCallback onMoved;
  final ValueChanged<String> onRemove;

  /// How to change what a tile stands for, or null when it can't be.
  final VoidCallback? Function(String id)? onEdit;

  /// Shown after the tiles. Can't be moved.
  final Widget? last;

  @override
  State<ReorderableTiles> createState() => _ReorderableTilesState();
}

class _ReorderableTilesState extends State<ReorderableTiles> {
  EdgeDraggingAutoScroller? _scroller;

  /// How close to the edge of the screen a drag scrolls the page.
  static const double _scrollZone = 100;

  @override
  void dispose() {
    _scroller?.stopAutoScroll();
    super.dispose();
  }

  void _scrollAtEdge(DragUpdateDetails details) {
    final scroller = _scroller ??= EdgeDraggingAutoScroller(
      Scrollable.of(context),
      velocityScalar: 30,
    );
    scroller.startAutoScrollIfNecessary(
      Rect.fromCenter(
        center: details.globalPosition,
        width: 1,
        height: _scrollZone,
      ),
    );
  }

  void _step(int index, int by) {
    widget.onMove(widget.ids[index], widget.ids[index + by]);
    widget.onMoved();
  }

  @override
  Widget build(BuildContext context) {
    final gap = context.appSpacing.verticalSm;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = ((constraints.maxWidth - gap) / 2).floorToDouble();
        final size = Size(width, width / widget.aspectRatio);
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (index, id) in widget.ids.indexed)
              SizedBox.fromSize(
                key: ValueKey(id),
                size: size,
                child: _tile(index, id, size),
              ),
            if (widget.last case final last?)
              SizedBox.fromSize(size: size, child: last),
          ],
        );
      },
    );
  }

  Widget _tile(int index, String id, Size size) {
    final tile = SizedBox.fromSize(size: size, child: widget.tileOf(id));
    final name = widget.nameOf(id);
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        Semantics(
          customSemanticsActions: {
            if (index > 0)
              const CustomSemanticsAction(label: 'Move earlier'): () =>
                  _step(index, -1),
            if (index < widget.ids.length - 1)
              const CustomSemanticsAction(label: 'Move later'): () =>
                  _step(index, 1),
          },
          child: DragTarget<String>(
            onWillAcceptWithDetails: (details) {
              final moved = details.data;
              if (moved == id || !widget.ids.contains(moved)) return false;
              widget.onMove(moved, id);
              return true;
            },
            builder: (_, _, _) => LongPressDraggable<String>(
              data: id,
              // The tile itself doesn't take touches.
              hitTestBehavior: HitTestBehavior.opaque,
              delay: const Duration(milliseconds: 200),
              onDragUpdate: _scrollAtEdge,
              onDragEnd: (_) {
                _scroller?.stopAutoScroll();
                widget.onMoved();
              },
              feedback: Opacity(opacity: 0.9, child: tile),
              childWhenDragging: Opacity(opacity: 0.3, child: tile),
              child: tile,
            ),
          ),
        ),
        if (widget.onEdit?.call(id) case final edit?)
          Positioned(
            top: -8,
            left: -8,
            child: IconButton(
              tooltip: 'Edit $name',
              onPressed: edit,
              icon: Icon(Icons.edit, color: context.appColors.ctaPrimary),
            ),
          ),
        Positioned(
          top: -8,
          right: -8,
          child: IconButton(
            tooltip: 'Remove $name',
            onPressed: () => widget.onRemove(id),
            icon: Icon(
              Icons.remove_circle,
              color: context.appColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
