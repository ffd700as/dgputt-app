/// Horizontal grid positions on the basket image.
///
/// The grid has been expanded to 9 columns to allow more fine grained
/// placement of hit and miss points. The values themselves are not shown in the
/// UI so they are simply enumerated from left to right.
enum BasketX { x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10, x11, x12 }

/// Vertical grid positions on the basket image.
///
/// There are now 10 rows which enables more precise mapping of putts. Similar
/// to [BasketX] the actual naming of the rows is not important as the indices
/// are stored.
enum BasketY { y0, y1, y2, y3, y4, y5, y6, y7, y8, y9, y10, y11, y12 }

class BasketPoint {
  final BasketX x;
  final BasketY y;

  const BasketPoint(this.x, this.y);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is BasketPoint &&
          runtimeType == other.runtimeType &&
          x == other.x &&
          y == other.y;

  @override
  int get hashCode => x.hashCode ^ y.hashCode;

  @override
  String toString() => 'BasketPoint($x, $y)';
}
