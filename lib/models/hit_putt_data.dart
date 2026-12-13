class HitPuttData {
  final String dst;
  final int putts;
  final double? hitPercentage;

  HitPuttData({required this.dst, this.hitPercentage, required this.putts});
}

class PuttPointData {
  final String dst;
  final double points;

  PuttPointData({required this.dst, required this.points});
}
