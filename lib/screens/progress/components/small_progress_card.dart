import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';

class SmallProgressCard extends StatelessWidget {
  final int? flex;
  final String? data;
  final String? subtitle;
  final Color? color;

  const SmallProgressCard({
    super.key,
    this.flex,
    this.data,
    this.subtitle,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Flexible(
      flex: flex!,
      child: SizedBox(
        width: double.infinity,
        height: 69,
        child: Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            side: BorderSide(color: color!, width: 4),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppText.body(data!, fontWeight: FontWeight.bold),
              AppText.label(subtitle!.toUpperCase()),
            ],
          ),
        ),
      ),
    );
  }
}
