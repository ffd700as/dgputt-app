import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/models/putter.dart';
import 'package:dgputt/providers/putting_lab/putter_battle_setup_provider.dart';
import 'package:dgputt/screens/putting_lab/add_putter_screen.dart';
import 'package:dgputt/screens/putting_lab/widgets/lab_widgets.dart';
import 'package:dgputt/screens/putting_lab/widgets/putting_lab_app_bar.dart';
import 'package:dgputt/services/putting_lab/putter_battle.dart';
import 'package:material_ui/material_ui.dart';

/// Picks the putters of a battle: the player's own on top, as many as they
/// like, and every other mold below. A new one joins the battle at once.
class PickPuttersScreen extends StatefulWidget {
  const PickPuttersScreen({super.key, required this.setup});

  final PutterBattleSetupProvider setup;

  @override
  State<PickPuttersScreen> createState() => _PickPuttersScreenState();
}

class _PickPuttersScreenState extends State<PickPuttersScreen> {
  final TextEditingController _search = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickPlastic(PutterMold mold) async {
    final String? id = await Navigator.push(
      context,
      MaterialPageRoute<String>(
        builder: (_) => AddPutterScreen(
          catalog: widget.setup.catalog,
          mold: mold,
          onAdd: widget.setup.addPutter,
        ),
      ),
    );
    // Back to the whole list, with the new one on top.
    if (id != null && mounted) setState(_search.clear);
  }

  Future<void> _type() async {
    final (String, String)? typed = await showTypePutterDialog(
      context,
      start: _search.text.trim(),
    );
    if (typed == null || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.setup.addPutter(typed.$1, typed.$2);
      _search.clear();
    } catch (e) {
      debugPrint('Putter not saved: $e');
      if (mounted) {
        showErrorSnackbar(
          'Putter not saved',
          'Check your connection and try again.',
          context,
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const PuttingLabAppBar(title: 'add putters'),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.setup,
          builder: (BuildContext context, _) => _content(widget.setup),
        ),
      ),
    );
  }

  Widget _content(PutterBattleSetupProvider setup) {
    final EdgeInsets page = context.appDimensions.paddingPage;
    final String query = _search.text.trim().toLowerCase();
    final List<Putter> own = [
      for (final Putter p in setup.putters)
        if ('${p.name} ${p.fullName}'.toLowerCase().contains(query)) p,
    ];
    final List<PutterMold> molds = setup.catalog.search(query);
    final List<Widget> top = [
      if (own.isNotEmpty) ...[
        _heading('Your putters'),
        for (final Putter p in own) _ownRow(setup, p),
      ],
      if (molds.isNotEmpty) _heading('Add a new one'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: page.copyWith(
            top: context.appSpacing.verticalMd,
            bottom: context.appSpacing.verticalSm,
          ),
          child: TextField(
            controller: _search,
            autocorrect: false,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search putters',
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: top.length + molds.length + 1,
            itemBuilder: (_, int i) {
              if (i < top.length) return top[i];
              final int m = i - top.length;
              if (m < molds.length) {
                return ListTile(
                  contentPadding: EdgeInsets.symmetric(horizontal: page.left),
                  title: AppText.body(
                    molds[m].name,
                    fontWeight: FontWeight.w600,
                  ),
                  subtitle: AppText.bodySmall(molds[m].maker),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: !setup.isFull,
                  onTap: () => _pickPlastic(molds[m]),
                );
              }
              return AppButton.text(
                label: 'Not in the list? Type it in',
                icon: Icons.edit,
                isLoading: _saving,
                disabled: setup.isFull,
                onPressed: _type,
              );
            },
          ),
        ),
        Padding(
          padding: page.copyWith(
            top: context.appSpacing.verticalSm,
            bottom: context.appSpacing.verticalSm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.appSpacing.verticalXs,
            children: [
              if (setup.isFull)
                AppText.bodySmall(
                  '${PutterBattle.maxPutters} putters is the most in one '
                  'battle.',
                  textAlign: TextAlign.center,
                ),
              AppButton.primary(
                label: setup.selected.isEmpty
                    ? 'Done'
                    : 'Done, ${labCount(setup.selected.length, 'putter')}',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _heading(String text) => Padding(
    padding: context.appDimensions.paddingPage.copyWith(
      top: context.appSpacing.verticalSm,
      bottom: context.appSpacing.verticalXs,
    ),
    child: AppText.heading2(text),
  );

  Widget _ownRow(PutterBattleSetupProvider setup, Putter putter) =>
      CheckboxListTile(
        contentPadding: EdgeInsets.symmetric(
          horizontal: context.appDimensions.paddingPage.left,
        ),
        activeColor: context.appColors.ctaPrimary,
        checkColor: context.appColors.onCtaPrimary,
        title: AppText.body(putter.shortName, fontWeight: FontWeight.w600),
        subtitle: AppText.bodySmall(putter.secondLine),
        value: setup.isSelected(putter.id),
        onChanged: setup.isFull && !setup.isSelected(putter.id)
            ? null
            : (_) => setup.toggle(putter.id),
      );
}
