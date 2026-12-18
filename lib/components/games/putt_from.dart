import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:material_ui/material_ui.dart';

class PuttFrom extends StatelessWidget {
  final int? gameInit;
  final int? finishedInit;
  final List? dstList;
  final String? dst;
  final bool? onlyOneDst;
  final bool? isJyly;
  final String? putts;

  const PuttFrom({
    super.key,
    this.gameInit,
    this.finishedInit,
    this.dstList,
    this.dst,
    this.onlyOneDst,
    this.putts,
    this.isJyly,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (gameInit! < finishedInit!)
          AppText.body('${putts!} from: ', context: context),
        if (gameInit! < finishedInit!) const VerticalGap.small(),
        AppText.body(
          onlyOneDst!
              ? dst!
              : gameInit! == finishedInit! && !isJyly!
              ? dstList![gameInit! - 1]
              : dstList![gameInit!],
          context: context,
          fontWeight: FontWeight.bold,
        ),
      ],
    );
  }
}
