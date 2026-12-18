import 'package:material_ui/material_ui.dart';

import '../models/round/basket_point.dart';

/// Map a raw tap [offset] (normalized 0..1) to a [BasketPoint] basket.
BasketPoint basketHitPoint(Offset offset) => _basketPoint(offset);

BasketPoint basketMissPoint(Offset offset) => _basketPoint(offset);

BasketPoint _basketPoint(Offset offset) {
  final x = (offset.dx * BasketX.values.length)
      .clamp(0, BasketX.values.length - 1)
      .floor();
  final y = (offset.dy * BasketY.values.length)
      .clamp(0, BasketY.values.length - 1)
      .floor();
  return BasketPoint(BasketX.values[x], BasketY.values[y]);
}
