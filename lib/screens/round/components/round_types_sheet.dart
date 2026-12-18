import 'package:dgputt/models/settings/round_type_def.dart';
import 'package:dgputt/providers/round/round_type_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import 'package:dgputt/screens/round/components/round_type_card.dart';
import 'package:dgputt/components/bottomsheet_scrollcontrolled.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/horizontal_gap.dart';

void showRoundTypeSettingsSheet(BuildContext context) {
  bottomSheetScrollcontrolled(
    context: context,
    header: 'Round Types',
    height: 0.9,
    content: const [_RoundTypeSettingsContent()],
  );
}

class _CreateRoundTypeDialog extends StatefulWidget {
  final RoundTypeDef? def;
  const _CreateRoundTypeDialog({this.def});

  @override
  State<_CreateRoundTypeDialog> createState() => _CreateRoundTypeDialogState();
}

class _CreateRoundTypeDialogState extends State<_CreateRoundTypeDialog> {
  late TextEditingController _titleController;
  late IconData _icon;
  late Color _color1;
  late Color _color2;

  @override
  void initState() {
    super.initState();
    final d = widget.def;
    _titleController = TextEditingController(text: d?.title ?? '');
    _icon = d?.icon ?? Icons.sports_golf;
    _color1 = d?.color1 ?? Colors.blue;
    _color2 = d?.color2 ?? Colors.blueAccent;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.def == null ? 'Create Round Type' : 'Edit Round Type'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(labelText: 'Title'),
              onChanged: (_) => setState(() {}),
            ),
            const VerticalGap.small(),
            Row(
              children: [
                AppText.bodySmall('Icon:', fontWeight: FontWeight.bold),
                IconButton(
                  icon: Icon(_icon),
                  onPressed: () async {
                    final chosen = await showDialog<IconData>(
                      context: context,
                      builder: (context) => const _IconPickerDialog(),
                    );
                    if (chosen != null) setState(() => _icon = chosen);
                  },
                ),
              ],
            ),
            Row(
              children: [
                AppText.bodySmall('Color 1:', fontWeight: FontWeight.bold),
                const HorizontalGap.small(),
                GestureDetector(
                  onTap: () async {
                    final c = await showDialog<Color>(
                      context: context,
                      builder: (context) =>
                          _ColorPickerDialog(initial: _color1),
                    );
                    if (c != null) setState(() => _color1 = c);
                  },
                  child: CircleAvatar(backgroundColor: _color1),
                ),
                const HorizontalGap.medium(),
                AppText.bodySmall('Color 2:', fontWeight: FontWeight.bold),
                const HorizontalGap.small(),
                GestureDetector(
                  onTap: () async {
                    final c = await showDialog<Color>(
                      context: context,
                      builder: (context) =>
                          _ColorPickerDialog(initial: _color2),
                    );
                    if (c != null) setState(() => _color2 = c);
                  },
                  child: CircleAvatar(backgroundColor: _color2),
                ),
              ],
            ),
            const VerticalGap.small(),
            RoundTypeCard(
              icon: _icon,
              title: _titleController.text.isEmpty
                  ? 'Preview'
                  : _titleController.text,
              colors: [_color1, _color2],
              onTap: () {},
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.error),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: context.appColors.success,
          ),
          onPressed: () {
            final title = _titleController.text.trim();
            if (title.isEmpty) return;
            Navigator.pop(
              context,
              RoundTypeDef(
                id: widget.def?.id ?? const Uuid().v4(),
                title: title,
                icon: _icon,
                color1: _color1,
                color2: _color2,
                enabled: widget.def?.enabled ?? true,
              ),
            );
          },
          child: AppText.body(
            'Save',
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
        ),
      ],
    );
  }
}

class _IconPickerDialog extends StatelessWidget {
  const _IconPickerDialog();

  @override
  Widget build(BuildContext context) {
    // Grouped icons for better organization
    const icons = [
      // Sports & Activities
      Icons.flag,
      Icons.event,
      Icons.star,
      Icons.emoji_events,
      Icons.leaderboard,
      Icons.casino,
      Icons.local_activity,
      Icons.cake,
      Icons.group,

      // Nature & Outdoors
      Icons.park,
      Icons.nature_people,
      Icons.terrain,
      Icons.hiking,
      Icons.landscape,
      Icons.forest,
      Icons.grass,
      Icons.eco,
      Icons.spa,
      Icons.outdoor_grill,
      Icons.beach_access,

      // Weather & Environment
      Icons.wb_sunny,
      Icons.cloud,
      Icons.nightlight_round,
      Icons.thunderstorm,
      Icons.water,

      // Travel & Navigation
      Icons.directions_walk,
      Icons.directions_run,
      Icons.flight,
      Icons.public,
      Icons.map,
      Icons.explore,

      // Animal Icons
      Icons.pets,
      Icons.bug_report,
      Icons.bug_report_outlined,
      Icons.bug_report_rounded,
      Icons.bug_report_sharp,
      Icons.bathtub, // for rubber duck debugging!
      Icons.set_meal, // fish
      Icons.emoji_nature, // butterfly, paw, etc.
      Icons.emoji_food_beverage, // bear mug
      Icons.emoji_emotions, // smiley face
      // Random Funny Icons
      Icons.sentiment_very_satisfied,
      Icons.sentiment_very_dissatisfied,
      Icons.mood,
      Icons.mood_bad,
      Icons.emoji_people,
      Icons.emoji_objects,
      Icons.emoji_transportation,
      Icons.emoji_symbols,
      Icons.emoji_flags,
      Icons.coffee,
      Icons.icecream,
      Icons.cake,
      Icons.fastfood,
      Icons.local_pizza,
      Icons.local_cafe,
      Icons.local_bar,
      Icons.sports_esports,
      Icons.sports_motorsports,
      Icons.toys,
      Icons.child_care,
      Icons.child_friendly,
      Icons.face,
      Icons.face_retouching_natural,
      Icons.face_6,
      Icons.rocket_launch,
      Icons.bubble_chart,
      Icons.waves,
      Icons.music_note,
      Icons.music_off,
      Icons.headphones,
      Icons.surfing,
      Icons.pool,
      Icons.snowboarding,
      Icons.skateboarding,
      Icons.kitesurfing,
      Icons.sledding,
      Icons.snowmobile,
      Icons.snowshoeing,
      Icons.sports_kabaddi,
      Icons.sports_handball,
      Icons.sports_mma,
      Icons.sports_tennis,
      Icons.sports_volleyball,
      Icons.sports_soccer,
      Icons.sports_basketball,
      Icons.sports_football,
      Icons.sports_golf,
      Icons.sports_cricket,
      Icons.sports_hockey,
      Icons.sports_baseball,
      Icons.sports_rugby,
      Icons.sports,
      Icons.casino,
      Icons.casino_outlined,
      Icons.casino_rounded,
      Icons.casino_sharp,
      Icons.cake_outlined,
      Icons.cake_rounded,
      Icons.cake_sharp,
    ];
    return AlertDialog(
      title: AppText.body('Select Icon', context: context),
      content: SizedBox(
        width: double.maxFinite,
        child: GridView.count(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          shrinkWrap: true,
          children: icons
              .map(
                (i) => IconButton(
                  icon: Icon(i),
                  onPressed: () => Navigator.pop(context, i),
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

class _ColorPickerDialog extends StatefulWidget {
  final Color initial;
  const _ColorPickerDialog({required this.initial});

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late Color _current;
  late TextEditingController _hexController;
  late TextEditingController _rController;
  late TextEditingController _gController;
  late TextEditingController _bController;

  @override
  void initState() {
    super.initState();
    _current = widget.initial;
    _hexController = TextEditingController(text: _toHex(_current));
    _rController = TextEditingController(text: _current.r.toString());
    _gController = TextEditingController(text: _current.g.toString());
    _bController = TextEditingController(text: _current.b.toString());
  }

  String _toHex(Color c) {
    String to2(int n) => n.toRadixString(16).padLeft(2, '0').toUpperCase();
    return '#${to2(c.r as int)}${to2(c.g as int)}${to2(c.b as int)}';
  }

  void _updateFromHex(String text) {
    final hex = text.replaceAll('#', '');
    if (hex.length == 6) {
      final rgb = int.tryParse(hex, radix: 16);
      if (rgb != null) {
        setState(() {
          _current = Color(0xFF000000 | rgb);
          _rController.text = _current.r.toString();
          _gController.text = _current.g.toString();
          _bController.text = _current.b.toString();
        });
      }
    }
  }

  void _updateFromRGB() {
    final r = int.tryParse(_rController.text) ?? 0;
    final g = int.tryParse(_gController.text) ?? 0;
    final b = int.tryParse(_bController.text) ?? 0;
    setState(() {
      _current = Color.fromARGB(
        255,
        r.clamp(0, 255),
        g.clamp(0, 255),
        b.clamp(0, 255),
      );
      _hexController.text = _toHex(_current);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: AppText.body('Pick Color', context: context),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColorPicker(
              pickerColor: _current,
              onColorChanged: (c) {
                setState(() {
                  _current = c;
                  _hexController.text = _toHex(c);
                  _rController.text = c.r.toString();
                  _gController.text = c.g.toString();
                  _bController.text = c.b.toString();
                });
              },
            ),
            const VerticalGap.small(),
            TextField(
              controller: _hexController,
              decoration: const InputDecoration(labelText: 'Hex (#RRGGBB)'),
              onChanged: _updateFromHex,
            ),
            const VerticalGap.small(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _rController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'R'),
                    onChanged: (_) => _updateFromRGB(),
                  ),
                ),
                const HorizontalGap.small(),
                Expanded(
                  child: TextField(
                    controller: _gController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'G'),
                    onChanged: (_) => _updateFromRGB(),
                  ),
                ),
                const HorizontalGap.small(),
                Expanded(
                  child: TextField(
                    controller: _bController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'B'),
                    onChanged: (_) => _updateFromRGB(),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.error),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: context.appColors.success,
          ),
          onPressed: () => Navigator.pop(context, _current),
          child: AppText.body(
            'Select',
            fontWeight: FontWeight.bold,
            color: context.appColors.onSecondary,
          ),
        ),
      ],
    );
  }
}

class _RoundTypeSettingsContent extends StatelessWidget {
  const _RoundTypeSettingsContent();

  bool _isDefault(String id) {
    return id == 'casual' || id == 'weekly' || id == 'nonPDGA' || id == 'pdga';
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<RoundTypeProvider>(context);
    return Column(
      children: [
        ...provider.types.map(
          (t) => ListTile(
            leading: Icon(t.icon),
            title: AppText.bodySmall(t.title, fontWeight: FontWeight.bold),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch.adaptive(
                  activeTrackColor: context.appColors.secondary,
                  value: t.enabled,
                  onChanged: (val) =>
                      provider.updateType(t.copyWith(enabled: val)),
                ),
                if (!_isDefault(t.id))
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () async {
                      final updated = await showDialog<RoundTypeDef>(
                        context: context,
                        builder: (_) => _CreateRoundTypeDialog(def: t),
                      );
                      if (updated != null) provider.updateType(updated);
                    },
                  ),
                if (!_isDefault(t.id))
                  IconButton(
                    icon: Icon(Icons.delete, color: context.appColors.error),
                    onPressed: () => provider.removeType(t.id),
                  ),
              ],
            ),
          ),
        ),
        const VerticalGap.large(),
        FloatingActionButton(
          onPressed: () async {
            final newType = await showDialog<RoundTypeDef>(
              context: context,
              builder: (context) => const _CreateRoundTypeDialog(),
            );
            if (newType != null) provider.addType(newType);
          },
          child: const Icon(Icons.add),
        ),
      ],
    );
  }
}
