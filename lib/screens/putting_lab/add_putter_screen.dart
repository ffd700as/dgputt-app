import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_battle_setup_provider.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:material_ui/material_ui.dart';

/// Picks a mold, then its plastic. Tapping the plastic adds the putter.
class AddPutterScreen extends StatefulWidget {
  const AddPutterScreen({super.key, required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  State<AddPutterScreen> createState() => _AddPutterScreenState();
}

class _AddPutterScreenState extends State<AddPutterScreen> {
  final TextEditingController _search = TextEditingController();
  PutterMold? _mold;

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

  Future<void> _add(String plasticId) async {
    if (_saving != null) return;
    setState(() => _saving = plasticId);
    try {
      await widget.setup.addPutter(_mold!, plasticId);
      if (mounted) Navigator.pop(context);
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

  @override
  Widget build(BuildContext context) {
    final PutterMold? mold = _mold;
    final PutterCatalog catalog = widget.setup.catalog;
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
                  onTap: () => _add(id),
                ),
          ];

    return PopScope(
      // Back from the plastics goes to the molds.
      canPop: mold == null,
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
