import 'package:material_ui/material_ui.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';

class LeagueCard extends StatelessWidget {
  final String title;
  final bool locked;
  final IconData icon;
  final Color color;
  final Function press;
  const LeagueCard({
    super.key,
    required this.title,
    required this.locked,
    required this.press,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    double opacity = locked ? 0.2 : 1;
    Color color = this.color.withValues(alpha: opacity);
    return Card(
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        splashColor: color,
        onTap: () {
          locked ? null : press();
        },
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: color.withValues(alpha: 0.05),
          ),
          child: Stack(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  locked
                      ? Icon(Icons.lock, color: color, size: 15)
                      : Container(),
                ],
              ),
              Center(
                child: Column(
                  children: [
                    Icon(icon, color: color, size: 30),
                    Text(
                      title.toLowerCase(),
                      style: context.appText.body
                          .copyWith(fontWeight: FontWeight.bold)
                          .copyWith(color: color),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
