import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/services/compete/rating/player_rating_lookup.dart';
import 'package:material_ui/material_ui.dart';

/// Inline `Rating 1523 (+12)` for one player.
///
/// Pass [rating] when the caller already knows the number - a rated round or
/// match carries it - and the lookup is skipped. Otherwise the current rating
/// is read once from `_competeMatches/ratings/{uid}`. Nothing renders until a
/// rating is known, so players who have never been rated get no empty line.
class PlayerRatingLabel extends StatefulWidget {
  const PlayerRatingLabel({
    super.key,
    required this.uid,
    this.rating,
    this.delta,
    this.compact = true,
    this.wrap,
  });

  final String? uid;

  /// Known rating, skipping the lookup.
  final int? rating;

  /// Signed movement to show in brackets. Omitted when null.
  final int? delta;

  /// Renders in the smaller label style rather than body text.
  final bool compact;

  /// Wraps the rendered line, for padding or a divider. Skipped along with the
  /// line itself when there is no rating to show.
  final Widget Function(BuildContext context, Widget child)? wrap;

  @override
  State<PlayerRatingLabel> createState() => _PlayerRatingLabelState();
}

class _PlayerRatingLabelState extends State<PlayerRatingLabel> {
  int? _rating;

  @override
  void initState() {
    super.initState();
    _rating = widget.rating;
    if (_rating == null) _loadRating();
  }

  @override
  void didUpdateWidget(covariant PlayerRatingLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.rating != oldWidget.rating || widget.uid != oldWidget.uid) {
      _rating = widget.rating;
      if (_rating == null) _loadRating();
    }
  }

  Future<void> _loadRating() async {
    final String uid = widget.uid ?? '';
    if (uid.isEmpty) return;
    final int? rating = await PlayerRatingLookup.currentRating(uid);
    if (!mounted || rating == null) return;
    setState(() => _rating = rating);
  }

  @override
  Widget build(BuildContext context) {
    final int? rating = _rating;
    if (rating == null) return const SizedBox.shrink();

    final int? delta = widget.delta;
    final Color deltaColor = (delta == null || delta == 0)
        ? context.appColors.textMuted
        : delta > 0
        ? context.appColors.success
        : context.appColors.error;

    final Widget line = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _text('Rating $rating', color: context.appColors.textMuted),
        if (delta != null) ...[
          const SizedBox(width: 4),
          _text(
            delta > 0 ? '(+$delta)' : '($delta)',
            color: deltaColor,
            fontWeight: FontWeight.bold,
          ),
        ],
      ],
    );

    return widget.wrap?.call(context, line) ?? line;
  }

  Widget _text(String value, {required Color color, FontWeight? fontWeight}) {
    return widget.compact
        ? AppText.label(value, color: color, fontWeight: fontWeight)
        : AppText.bodySmall(value, color: color, fontWeight: fontWeight);
  }
}
