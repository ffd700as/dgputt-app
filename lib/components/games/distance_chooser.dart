import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:material_ui/material_ui.dart';

class DistanceChooser extends StatelessWidget {
  final List<String?>? dst;
  final List? fullDst;
  final bool? range;
  final Function? press;
  final int? crossAxisCount;
  final int? itemCount;
  final int? maxDstHelper;

  const DistanceChooser({
    super.key,
    this.dst,
    this.press,
    this.crossAxisCount,
    this.itemCount,
    this.fullDst,
    this.range,
    this.maxDstHelper,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: EdgeInsets.symmetric(
        horizontal: context.appDimensions.paddingPage.horizontal / 2,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount!,
        childAspectRatio: 1,
        crossAxisSpacing: context.appSpacing.verticalSm,
        mainAxisSpacing: context.appSpacing.verticalSm,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        return AppButton.outlined(
          onPressed: () {
            press!(index);
          },
          label: range!
              ? '${dst![index]}-${fullDst![index + maxDstHelper!]}'
              : (dst![index] ?? ''),
        );
      },
    );
  }
}
