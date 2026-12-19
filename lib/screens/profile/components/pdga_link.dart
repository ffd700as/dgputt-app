import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/providers/pdga_provider.dart';
import 'package:dgputt/utils/launch_url.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/app_button.dart';

class PdgaLink extends StatelessWidget {
  const PdgaLink({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppText.heading2('PDGA')),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: Consumer<PdgaProvider>(
          builder: (context, value, _) {
            bool isLinked = value.isPdgaLinked;
            String pdgaNumber = value.pdgaNumber;
            String displayName = value.displayName;
            return value.isLoading
                ? const Center(child: CircularProgressIndicator.adaptive())
                : Column(
                    children: [
                      PdgaLinkInfoTile(
                        pdgaNumber: pdgaNumber,
                        displayName: displayName,
                        isLinked: isLinked,
                      ),
                      !isLinked
                          // Expanded so the stepper scrolls: with the
                          // keyboard up its Continue button would otherwise
                          // sit below the keyboard, out of reach.
                          ? Expanded(child: PdgaLinkStepper(value: value))
                          : Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: AppButton.primary(
                                label: 'Unlink your PDGA account',
                                onPressed: (() async {
                                  await value.unlinkPdga(context);
                                  if (context.mounted) {
                                    showSuccessSnackbar(
                                      'Link removed',
                                      'Your dgputt- and PDGA accounts are successfully unlinked.',
                                      context,
                                    );
                                  }
                                }) as void Function()?,
                                icon: Icons.link_off,
                                isLoading: false,
                              ),
                            ),
                    ],
                  );
          },
        ),
      ),
    );
  }
}

class PdgaLinkInfoTile extends StatelessWidget {
  final String pdgaNumber, displayName;
  final bool isLinked;
  const PdgaLinkInfoTile({
    super.key,
    required this.pdgaNumber,
    required this.isLinked,
    required this.displayName,
  });

  @override
  Widget build(BuildContext context) {
    String url = isLinked
        ? 'https://www.pdga.com/player/$pdgaNumber'
        : 'https://www.pdga.com/player/1';
    return Container(
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: context.appColors.primary.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          isLinked
              ? AppText.bodySmall(
                  'Your dgputt account is linked with your PDGA account, #$pdgaNumber.',
                )
              : AppText.bodySmall(
                  'Link your dgputt account with your PDGA account.\n',
                ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Row(
              children: [
                InkWell(
                  onTap: () async => await openUrl(url),
                  child: Text(
                    '$displayName ',
                    style: context.appText.body
                        .copyWith(fontWeight: FontWeight.bold)
                        .copyWith(color: context.appColors.secondary),
                  ),
                ),
                const Icon(Icons.open_in_new, size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PdgaLinkStepper extends StatefulWidget {
  final PdgaProvider value;
  const PdgaLinkStepper({super.key, required this.value});

  @override
  State<PdgaLinkStepper> createState() => _PdgaLinkStepperState();
}

class _PdgaLinkStepperState extends State<PdgaLinkStepper> {
  int currentStep = 0;

  TextEditingController pdgaNumberController = TextEditingController();
  TextEditingController emailController = TextEditingController();
  TextEditingController codeController = TextEditingController();

  String pdgaError = '';
  String emailError = '';
  String codeError = '';

  bool _isValidEmail(String value) {
    final String email = value.trim();
    if (email.isEmpty) return false;
    if (email.contains(' ')) return false;
    final int at = email.indexOf('@');
    if (at <= 0 || at != email.lastIndexOf('@')) return false;
    if (at >= email.length - 3) return false;
    final String domain = email.substring(at + 1);
    final int dot = domain.lastIndexOf('.');
    if (dot <= 0 || dot >= domain.length - 2) return false;
    return true;
  }

  Future<void> onStepContinue() async {
    String pdgaNumber = pdgaNumberController.text;
    String email = emailController.text;
    String verificationCode = codeController.text;
    if (currentStep == 0) {
      if (pdgaNumber.isEmpty) {
        setState(() {
          pdgaError = 'PDGA number is required';
        });
        return;
      }
      widget.value.setPdgaNumber(pdgaNumber);
      setState(() {
        pdgaError = '';
        currentStep += 1;
      });
    } else if (currentStep == 1) {
      if (email.isEmpty) {
        setState(() {
          emailError = 'Email is required';
        });
        return;
      } else if (!_isValidEmail(email)) {
        setState(() {
          emailError = 'Invalid email';
        });
        return;
      }
      await widget.value.sendVerificationCode(email, context);

      setState(() {
        emailError = '';
        currentStep += 1;
      });
    } else if (currentStep == 2) {
      if (verificationCode.isEmpty) {
        setState(() {
          codeError = 'Verification code is required';
        });
        return;
      } else if (verificationCode != widget.value.verificationCode) {
        setState(() {
          codeError = 'Invalid- or not matching code';
        });
      } else {
        await widget.value.linkPdga(pdgaNumber, verificationCode, context);
        setState(() {
          codeError = '';
        });

        if (!mounted) return;
        showSuccessSnackbar(
          'Link created',
          'Your dgputt- and PDGA accounts are successfully linked.',
          context,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stepper(
      connectorColor: WidgetStatePropertyAll(
        context.appColors.secondary.withValues(alpha: 0.5),
      ),
      currentStep: currentStep,
      onStepTapped: (value) => setState(() => currentStep = value),
      onStepContinue: () => onStepContinue(),
      onStepCancel: () =>
          setState(() => currentStep == 0 ? currentStep = 0 : currentStep -= 1),
      steps: [
        Step(
          title: AppText.body('Enter your PDGA number', context: context),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: pdgaNumberController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onStepContinue(),
                decoration: const InputDecoration(labelText: 'PDGA Number'),
              ),
              Text(
                pdgaError,
                style: context.appText.bodySmall.copyWith(
                  color: context.appColors.error,
                ),
              ),
            ],
          ),
        ),
        Step(
          title: AppText.body(
            'Enter the email associated with your PDGA account',
            context: context,
          ),
          content: widget.value.isSendingEmail
              ? const Center(child: CircularProgressIndicator.adaptive())
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onStepContinue(),
                      decoration: const InputDecoration(labelText: 'Email'),
                    ),
                    Text(
                      emailError,
                      style: context.appText.bodySmall.copyWith(
                        color: context.appColors.error,
                      ),
                    ),
                  ],
                ),
        ),
        Step(
          title: AppText.body('Verify your PDGA account', context: context),
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.body(
                'Verify your PDGA account by entering the code sent to your email.',
                context: context,
              ),
              TextField(
                controller: codeController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => onStepContinue(),
                decoration: const InputDecoration(
                  labelText: 'Verification Code',
                ),
              ),
              Text(
                codeError,
                style: context.appText.bodySmall.copyWith(
                  color: context.appColors.error,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
