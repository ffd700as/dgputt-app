import 'package:material_ui/material_ui.dart';

class RoundTypeDef {
  final String id;
  final String title;
  final IconData icon;
  final Color color1;
  final Color color2;
  final bool enabled;

  const RoundTypeDef({
    required this.id,
    required this.title,
    required this.icon,
    required this.color1,
    required this.color2,
    this.enabled = true,
  });

  RoundTypeDef copyWith({
    String? id,
    String? title,
    IconData? icon,
    Color? color1,
    Color? color2,
    bool? enabled,
  }) {
    return RoundTypeDef(
      id: id ?? this.id,
      title: title ?? this.title,
      icon: icon ?? this.icon,
      color1: color1 ?? this.color1,
      color2: color2 ?? this.color2,
      enabled: enabled ?? this.enabled,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'icon': icon.codePoint,
      'fontFamily': icon.fontFamily,
      'color1': color1,
      'color2': color2,
      'enabled': enabled,
    };
  }

  static RoundTypeDef fromJson(Map<String, dynamic> json) {
    final int codePoint = json['icon'] as int;
    final String fontFamily = json['fontFamily'] as String;
    return RoundTypeDef(
      id: json['id'] as String,
      title: json['title'] as String,
      // ignore: non_const_argument_for_const_parameter
      icon: IconData(codePoint, fontFamily: fontFamily),
      color1: Color(json['color1'] as int),
      color2: Color(json['color2'] as int),
      enabled: (json['enabled'] as bool?) ?? true,
    );
  }
}
