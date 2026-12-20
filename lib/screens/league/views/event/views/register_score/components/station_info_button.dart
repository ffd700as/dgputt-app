import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/models/format_config.dart';
import 'package:dgputt/services/league/event_about_service.dart';
import 'package:material_ui/material_ui.dart';

/// The "i" in score entry: opens the admin's description of the station on
/// screen. Takes no room when there is nothing to read.
class StationInfoButton extends StatelessWidget {
  const StationInfoButton({
    super.key,
    required this.format,
    required this.stationIndex,
  });

  final FormatConfig? format;

  /// Station being played (0 = S1), or null when each player is at their
  /// own, which lists every station that has a description.
  final int? stationIndex;

  /// True when the button has something to show.
  static bool hasInfo(FormatConfig? format, int? stationIndex) =>
      _describedStations(format, stationIndex).isNotEmpty;

  static List<int> _describedStations(FormatConfig? format, int? index) {
    final List<StationDef> stations = format?.stations ?? const <StationDef>[];
    return <int>[
      for (int i = 0; i < stations.length; i++)
        if ((index == null || i == index) && stations[i].description != null) i,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final List<int> described = _describedStations(format, stationIndex);
    if (described.isEmpty) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Station info',
      visualDensity: VisualDensity.compact,
      icon: Icon(Icons.info_outline, color: context.appColors.textPrimary),
      onPressed: () => _open(context, format!.stations, described),
    );
  }

  void _open(BuildContext context, List<StationDef> stations, List<int> shown) {
    bottomSheetScrollcontrolled(
      context: context,
      header: 'Station info',
      height: 0.5,
      content: [
        for (final int i in shown) ...[
          AppText.body(
            EventAboutService.stationTitle(stations[i], i),
            fontWeight: FontWeight.bold,
          ),
          const VerticalGap.tiny(),
          AppText.body(stations[i].description!),
          const VerticalGap.medium(),
        ],
      ],
    );
  }
}
