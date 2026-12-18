import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/providers/league_event_provider.dart';
import 'package:dgputt/services/league/event_pin_service.dart';
import 'package:dgputt/screens/league/views/event/views/registration/components/division_selection_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_text.dart';

class EnterPinDialog extends StatefulWidget {
  final LeagueEventProvider leagueEventProvider;

  const EnterPinDialog({super.key, required this.leagueEventProvider});

  @override
  EnterPinDialogState createState() => EnterPinDialogState();
}

class EnterPinDialogState extends State<EnterPinDialog> {
  final FocusNode _focusNode1 = FocusNode();
  final FocusNode _focusNode2 = FocusNode();
  final FocusNode _focusNode3 = FocusNode();
  final FocusNode _focusNode4 = FocusNode();

  final TextEditingController _controller1 = TextEditingController();
  final TextEditingController _controller2 = TextEditingController();
  final TextEditingController _controller3 = TextEditingController();
  final TextEditingController _controller4 = TextEditingController();

  bool _isLoading = false; // To manage loading state
  String _errorMessage = 'Wrong PIN. Try again.'; // To show error messages
  double _errorHeight = 0; // To manage error message visibility

  @override
  void initState() {
    super.initState();
    // Initialize listeners for all controllers
    final List<TextEditingController> controllers = [
      _controller1,
      _controller2,
      _controller3,
      _controller4,
    ];
    for (var controller in controllers) {
      controller.addListener(() => _onTextChanged());
    }
  }

  void _onTextChanged() {
    // Immediately move focus to the next field after a digit is entered.
    if (_controller1.text.length == 1) {
      FocusScope.of(context).requestFocus(_focusNode2);
    }
    if (_controller2.text.length == 1) {
      FocusScope.of(context).requestFocus(_focusNode3);
    }
    if (_controller3.text.length == 1) {
      FocusScope.of(context).requestFocus(_focusNode4);
    }
    // No need to automatically focus after the fourth digit; start validation instead.
    if (_controller1.text.length == 1 &&
        _controller2.text.length == 1 &&
        _controller3.text.length == 1 &&
        _controller4.text.length == 1) {
      _validatePin();
    }
  }

  void _validatePin() async {
    setState(() {
      _isLoading = true; // Show loading indicator
    });

    // Concatenate the inputs to form the entered PIN
    String enteredPin =
        _controller1.text +
        _controller2.text +
        _controller3.text +
        _controller4.text;

    // The PIN is checked by a Cloud Function, so the app never reads it.
    final eventRef = widget.leagueEventProvider.eventRef;
    final PinCheckResult result = eventRef == null
        ? PinCheckResult.failed
        : await const EventPinService().verify(
            eventRef: eventRef,
            pin: enteredPin,
          );
    if (!mounted) return;

    if (result == PinCheckResult.correct) {
      String? division;
      if (widget.leagueEventProvider.divisionsEnabled &&
          !widget.leagueEventProvider.isDoubles) {
        division = await pickDivisionForEvent(
          context: context,
          provider: widget.leagueEventProvider,
        );
        if (division == null) {
          setState(() {
            _isLoading = false;
          });
          return;
        }
      }
      // Correct PIN
      final String? uid = widget.leagueEventProvider.uid;
      if (uid == null) {
        setState(() {
          _isLoading = false;
        });
        return;
      }
      await widget.leagueEventProvider.joinEvent(
        uid,
        false,
        false,
        widget.leagueEventProvider.rounds,
        division: division,
      );

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      }); // Hide loading indicator
      Navigator.pop(context); // Close the dialog
      showSuccessSnackbar(
        'Registered',
        'You are registered for the event!',
        context,
      );
      // Optionally, close the dialog or navigate after success
    } else {
      // Wrong PIN, reset fields and show error message
      setState(() {
        _errorMessage = switch (result) {
          PinCheckResult.tooManyAttempts =>
            'Too many wrong PINs. Try again later.',
          PinCheckResult.failed => 'Could not check the PIN. Try again.',
          _ => 'Wrong PIN. Try again.',
        };
        _errorHeight = 48;
        _isLoading = false; // Hide loading indicator
        // Clear all text fields
        _controller1.clear();
        _controller2.clear();
        _controller3.clear();
        _controller4.clear();
        // Focus the first input field again for retry
        FocusScope.of(context).requestFocus(_focusNode1);
        Future.delayed(const Duration(seconds: 2), () {
          setState(() {
            _errorHeight = 0;
          });
        });
      });
    }
  }

  @override
  void dispose() {
    _focusNode1.dispose();
    _focusNode2.dispose();
    _focusNode3.dispose();
    _focusNode4.dispose();
    _controller1.dispose();
    _controller2.dispose();
    _controller3.dispose();
    _controller4.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Wrap your content in a SingleChildScrollView to avoid layout issues
    return AlertDialog(
      title: AppText.body('Enter League PIN', context: context),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildPinInput(_focusNode1, _controller1),
                _buildPinInput(_focusNode2, _controller2),
                _buildPinInput(_focusNode3, _controller3),
                _buildPinInput(_focusNode4, _controller4),
              ],
            ),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: CircularProgressIndicator.adaptive(),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              height: _errorHeight,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _errorMessage,
                  style: TextStyle(color: context.appColors.error),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          child: Text(
            'Cancel',
            style: context.appText.body
                .copyWith(fontWeight: FontWeight.bold)
                .copyWith(color: context.appColors.error),
          ),
        ),
      ],
    );
  }

  Widget _buildPinInput(FocusNode focusNode, TextEditingController controller) {
    return SizedBox(
      width: 50,
      child: TextFormField(
        focusNode: focusNode,
        controller: controller,
        autofocus: focusNode == _focusNode1,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(counterText: ""),
      ),
    );
  }
}
