import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:material_ui/material_ui.dart';

/// Picks a mold, then its plastic. Tapping the plastic adds the putter. One
/// that is not in the catalog can be typed. Pops with the id of the putter.
class AddPutterScreen extends StatefulWidget {
  const AddPutterScreen({
    super.key,
    required this.catalog,
    required this.onAdd,
    this.mold,
  });

  final PutterCatalog catalog;

  /// Already chosen, so only the plastic is asked for.
  final PutterMold? mold;

  /// Saves a mold in a plastic and returns the id of the putter.
  final Future<String> Function(String moldId, String plasticId) onAdd;

  @override
  State<AddPutterScreen> createState() => _AddPutterScreenState();
}

class _AddPutterScreenState extends State<AddPutterScreen> {
  final TextEditingController _search = TextEditingController();
  late PutterMold? _mold = widget.mold;

  /// The plastic being saved.
  String? _saving;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _pick(PutterMold? mold) => setState(() {
    _mold = mold;
    _search.clear();
  });

  Future<void> _add(String moldId, String plasticId) async {
    if (_saving != null) return;
    setState(() => _saving = plasticId);
    try {
      final String id = await widget.onAdd(moldId, plasticId);
      if (mounted) Navigator.pop(context, id);
    } catch (e) {
      debugPrint('Putter not saved: $e');
      if (!mounted) return;
      setState(() => _saving = null);
      showErrorSnackbar(
        'Putter not saved',
        'Check your connection and try again.',
        context,
      );
    }
  }

  Future<void> _type() async {
    final (String, String)? typed = await showTypePutterDialog(
      context,
      mold: _mold,
      start: _search.text.trim(),
    );
    if (typed != null && mounted) await _add(typed.$1, typed.$2);
  }

  @override
  Widget build(BuildContext context) {
    final PutterMold? mold = _mold;
    final PutterCatalog catalog = widget.catalog;
    final String query = _search.text.trim();
    final List<Widget> rows = mold == null
        ? [
            for (final PutterMold m in catalog.search(query))
              _row(
                title: m.name,
                subtitle: m.maker,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pick(m),
              ),
          ]
        : [
            for (final String id in mold.plasticIds)
              if ((catalog.plastics[id] ?? id).toLowerCase().contains(
                query.toLowerCase(),
              ))
                _row(
                  title: catalog.plastics[id] ?? id,
                  trailing: _saving == id
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator.adaptive(),
                        )
                      : const Icon(Icons.add),
                  onTap: () => _add(mold.id, id),
                ),
          ];

    return PopScope(
      // Back from the plastics goes to the molds.
      canPop: mold == widget.mold,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) _pick(null);
      },
      child: Scaffold(
        appBar: PuttingLabAppBar(title: mold?.name ?? 'add a putter'),
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: context.appDimensions.paddingPage.copyWith(
                  top: context.appSpacing.verticalMd,
                  bottom: context.appSpacing.verticalSm,
                ),
                child: TextField(
                  controller: _search,
                  autocorrect: false,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: mold == null
                        ? 'Search all molds'
                        : 'Which plastic?',
                  ),
                ),
              ),
              Expanded(
                child: rows.isEmpty
                    ? Padding(
                        padding: context.appDimensions.paddingPage,
                        child: AppText.body(
                          'No match for "$query".',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : ListView.builder(
                        // A new list starts at the top.
                        key: ValueKey<String?>(mold?.id),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: rows.length,
                        itemBuilder: (_, int i) => rows[i],
                      ),
              ),
              AppButton.text(
                label: 'Not in the list? Type it in',
                icon: Icons.edit,
                isLoading: _saving != null,
                onPressed: _type,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row({
    required String title,
    String? subtitle,
    required Widget trailing,
    required VoidCallback onTap,
  }) => ListTile(
    contentPadding: EdgeInsets.symmetric(
      horizontal: context.appDimensions.paddingPage.left,
    ),
    title: AppText.body(title, fontWeight: FontWeight.w600),
    subtitle: subtitle == null ? null : AppText.bodySmall(subtitle),
    trailing: trailing,
    onTap: onTap,
  );
}

/// Lets the player type a putter, or only the plastic of [mold]. [start] is
/// what they searched for in vain, probably what they want. Returns the mold
/// and the plastic.
Future<(String, String)?> showTypePutterDialog(
  BuildContext context, {
  PutterMold? mold,
  required String start,
}) => showDialog<(String, String)>(
  context: context,
  builder: (_) => _TypePutterDialog(mold: mold, start: start),
);

class _TypePutterDialog extends StatefulWidget {
  const _TypePutterDialog({required this.mold, required this.start});

  final PutterMold? mold;
  final String start;

  @override
  State<_TypePutterDialog> createState() => _TypePutterDialogState();
}

class _TypePutterDialogState extends State<_TypePutterDialog> {
  late final TextEditingController _mold = TextEditingController(
    text: widget.mold == null ? widget.start : null,
  );
  late final TextEditingController _plastic = TextEditingController(
    text: widget.mold == null ? null : widget.start,
  );

  @override
  void dispose() {
    _mold.dispose();
    _plastic.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController controller, String label) => TextField(
    controller: controller,
    maxLength: 30,
    textCapitalization: TextCapitalization.words,
    onChanged: (_) => setState(() {}),
    decoration: InputDecoration(labelText: label, counterText: ''),
  );

  @override
  Widget build(BuildContext context) {
    final String mold = widget.mold?.id ?? _mold.text.trim();
    final String plastic = _plastic.text.trim();
    return AlertDialog(
      title: AppText.heading2(widget.mold?.name ?? 'Your putter'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.mold == null) _field(_mold, 'Mold'),
          _field(_plastic, 'Plastic'),
        ],
      ),
      actions: [
        AppButton.text(
          label: 'Cancel',
          onPressed: () => Navigator.pop(context),
        ),
        AppButton.primary(
          label: 'Add',
          disabled: mold.isEmpty || plastic.isEmpty,
          onPressed: () => Navigator.pop(context, (mold, plastic)),
        ),
      ],
    );
  }
}
