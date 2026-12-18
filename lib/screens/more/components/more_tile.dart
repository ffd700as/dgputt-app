import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class MoreTile extends StatelessWidget {
  final Function? press;
  final Widget? leading;
  final IconData? trailing;
  final String? title;
  final String? subtitle;
  final Color? color;
  const MoreTile({
    super.key,
    this.press,
    this.leading,
    this.trailing,
    this.title,
    this.subtitle,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        minLeadingWidth: 0,
        onTap: press as void Function()?,
        leading: Container(
          height: 30,
          width: 30,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(5),
          ),
          child: leading,
        ),
        title: AppText.body(title!, context: context),
        subtitle: subtitle == null
            ? null
            : AppText.bodySmall(
                subtitle!,
                context: context,
                color: context.appColors.textMuted,
              ),
        trailing: Icon(
          trailing,
          size: 20,
          color: context.appColors.textPrimary,
        ),
      ),
    );
  }
}
