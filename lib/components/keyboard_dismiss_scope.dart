import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide keyboard handling, placed once in `MaterialApp.builder` so it
/// covers every screen, dialog and bottom sheet without touching each field.
///
/// * A tap outside the focused text field closes the keyboard. A drag
///   (scrolling a list or panning a map) does not, and neither does a tap
///   on another text field, so moving between fields never flickers the
///   keyboard. The tap itself is not consumed: the button, list tile or map
///   under the finger still gets it.
/// * On iOS, number and phone pads have no return key. While one is open a
///   small "Done" bar sits on top of it. Done does what a return key would
///   (runs the field's onSubmitted / onFieldSubmitted, or moves on for
///   `TextInputAction.next`) and closes the keyboard. The bar's height is
///   added to [MediaQueryData.viewInsets] so scaffolds, sheets and dialogs
///   keep their content above it.
class KeyboardDismissScope extends StatefulWidget {
  const KeyboardDismissScope({super.key, required this.child});

  final Widget child;

  /// Height of the iOS Done bar, matching the system input accessory bar.
  static const double doneBarHeight = 44;

  @override
  State<KeyboardDismissScope> createState() => _KeyboardDismissScopeState();
}

class _KeyboardDismissScopeState extends State<KeyboardDismissScope> {
  /// Where the current pointer went down outside the focused field, so a tap
  /// can be told apart from a drag when it comes up.
  final Map<int, Offset> _downPositions = {};

  /// The focused field, when it uses an iOS keyboard without a return key.
  EditableTextState? _numericField;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChanged);
    _onFocusChanged();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    super.dispose();
  }

  // ------------------------------------------------------------ tap outside

  void _onTapOutsideDown(EditableTextTapOutsideIntent intent) {
    final PointerDownEvent event = intent.pointerDownEvent;
    _downPositions[event.pointer] = event.position;
  }

  void _onTapOutsideUp(EditableTextTapUpOutsideIntent intent) {
    final PointerUpEvent event = intent.pointerUpEvent;
    final Offset? down = _downPositions.remove(event.pointer);
    if (down == null) return;
    // Moved too far to be a tap: the user was scrolling or panning.
    if ((event.position - down).distance > kTouchSlop) return;
    // Landed on another editable field: let that field take focus and keep
    // the keyboard up instead of closing and reopening it.
    if (_hitsEditableField(event)) return;

    final FocusNode node = intent.focusNode;
    // Decide after the frame, once any focus change the tap caused (another
    // field, or a dialog with an autofocus field) has been applied.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (node.hasFocus) node.unfocus();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  bool _hitsEditableField(PointerEvent event) {
    final HitTestResult result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, event.position, event.viewId);
    return result.path.any(
      (entry) =>
          entry.target is RenderEditable &&
          !(entry.target as RenderEditable).readOnly,
    );
  }

  // --------------------------------------------------------------- done bar

  void _onFocusChanged() {
    final EditableTextState? field = _numericFieldFor(
      FocusManager.instance.primaryFocus,
    );
    if (field != _numericField && mounted) {
      setState(() => _numericField = field);
    }
  }

  static EditableTextState? _numericFieldFor(FocusNode? node) {
    if (defaultTargetPlatform != TargetPlatform.iOS) return null;
    final BuildContext? context = node?.context;
    if (context == null) return null;
    final EditableTextState? state = context
        .findAncestorStateOfType<EditableTextState>();
    if (state == null || state.widget.focusNode != node) return null;
    if (state.widget.readOnly) return null;
    return _hasNoReturnKey(state.widget.keyboardType) ? state : null;
  }

  /// iOS shows numberPad / decimalPad / phonePad for these, none of which
  /// has a return key. A signed number gets numbersAndPunctuation, which does.
  static bool _hasNoReturnKey(TextInputType type) {
    if (type.index == TextInputType.phone.index) return true;
    return type.index == TextInputType.number.index && type.signed != true;
  }

  void _onDonePressed() {
    final EditableTextState? field = _numericField;
    if (field == null || !field.mounted) return;
    final TextInputAction action =
        field.widget.textInputAction ?? TextInputAction.done;
    // Same path as a return key: onSubmitted / onFieldSubmitted /
    // onEditingComplete, and focus traversal for next / previous.
    field.performAction(action);
    final bool movesFocus =
        action == TextInputAction.next || action == TextInputAction.previous;
    if (!movesFocus && field.mounted && field.widget.focusNode.hasFocus) {
      field.widget.focusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mediaQuery = MediaQuery.of(context);
    final double keyboardHeight = mediaQuery.viewInsets.bottom;
    final bool showDoneBar = _numericField != null && keyboardHeight > 0;

    return Actions(
      actions: <Type, Action<Intent>>{
        EditableTextTapOutsideIntent:
            CallbackAction<EditableTextTapOutsideIntent>(
              onInvoke: _onTapOutsideDown,
            ),
        EditableTextTapUpOutsideIntent:
            CallbackAction<EditableTextTapUpOutsideIntent>(
              onInvoke: _onTapOutsideUp,
            ),
      },
      child: Stack(
        children: [
          // Always the same widget in the same slot, so toggling the bar
          // never rebuilds the app below it from scratch.
          MediaQuery(
            data: showDoneBar
                ? mediaQuery.copyWith(
                    viewInsets: mediaQuery.viewInsets.copyWith(
                      bottom:
                          keyboardHeight + KeyboardDismissScope.doneBarHeight,
                    ),
                  )
                : mediaQuery,
            child: widget.child,
          ),
          if (showDoneBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: keyboardHeight,
              // Part of the text field's tap region: tapping the bar is not a
              // tap outside the field.
              child: TextFieldTapRegion(
                child: _DoneBar(
                  label:
                      _numericField?.widget.textInputAction ==
                          TextInputAction.next
                      ? 'Next'
                      : 'Done',
                  onPressed: _onDonePressed,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DoneBar extends StatelessWidget {
  const _DoneBar({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Material(
      color: colors.surface,
      child: Container(
        height: KeyboardDismissScope.doneBarHeight,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.surfaceMutedStrong)),
        ),
        alignment: Alignment.centerRight,
        padding: context.appDimensions.paddingSmall,
        child: AppButton.text(
          label: label,
          onPressed: onPressed,
          size: AppButtonSize.compact,
        ),
      ),
    );
  }
}
