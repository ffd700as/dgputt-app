import 'package:dgputt/components/error_snackbar.dart';
import 'package:dgputt/components/success_snackbar.dart';
import 'package:dgputt/components/rounded_logo.dart';
import 'package:dgputt/design_system/app_button.dart';
import 'package:dgputt/design_system/app_text.dart';
import 'package:dgputt/design_system/app_theme_extension.dart';
import 'package:dgputt/design_system/vertical_gap.dart';
import 'package:dgputt/providers/user_flow_provider.dart';
import 'package:dgputt/screens/auth/landing_page.dart';
import 'package:dgputt/services/auth/auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum AuthMode { signin, signup, resetPassword }

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    var userFlowProvider = Provider.of<UserFlowProvider>(context);
    return userFlowProvider.seenLanding == false
        ? const LandingPage()
        : Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                padding: context.appDimensions.paddingPage,
                child: const Center(child: AuthSection()),
              ),
            ),
          );
  }
}

class AuthSection extends StatefulWidget {
  const AuthSection({super.key});

  @override
  AuthSectionState createState() => AuthSectionState();
}

class AuthSectionState extends State<AuthSection> {
  // init authmode is Signup
  AuthMode _authMode = AuthMode.signup;

  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  final TextEditingController displaynameController = TextEditingController();

  bool isLoading = false;
  bool isObscure = true;

  // Signs user inn / Signs user up / Sends resetpassword email
  Future<void> _submit() async {
    setState(() {
      isLoading = true;
    });
    try {
      if (_authMode == AuthMode.signin) {
        await Provider.of<AuthService>(
          context,
          listen: false,
        ).signIn(emailController.text, passwordController.text, context);
      } else if (_authMode == AuthMode.signup) {
        await Provider.of<AuthService>(context, listen: false).signUp(
          emailController.text.trim(),
          passwordController.text.trim(),
          displaynameController.text.trim(),
          context,
        );
      } else if (_authMode == AuthMode.resetPassword) {
        await FirebaseAuth.instance.sendPasswordResetEmail(
          email: emailController.text.trim(),
        );
        if (!mounted) return;
        showSuccessSnackbar(
          'Please check your email',
          'An email has been sent to you with further instructions on how to reset your password.',
          context,
        );
        setState(() {
          _authMode = AuthMode.signin;
        });
      }
    } catch (e) {
      if (!mounted) return;
      showErrorSnackbar('An error occurred', e.toString(), context);
    } finally {
      setState(() {
        isLoading = false;
      });
    }
  }

  // Switches between Signin- and Signup-mode
  void _switchAuthMode() {
    if (_authMode == AuthMode.signin) {
      setState(() {
        _authMode = AuthMode.signup;
        passwordController.clear();
      });
    } else {
      setState(() {
        _authMode = AuthMode.signin;
        passwordController.clear();
      });
    }
  }

  // Changes obscure text in password field
  void _viewPassword() {
    setState(() {
      isObscure = !isObscure;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        buildLogoHeaderIntrotext(context),
        buildEmailTextField(),
        const VerticalGap.small(),
        _authMode != AuthMode.resetPassword
            ? buildPasswordTextField()
            : const SizedBox.shrink(),
        _authMode == AuthMode.signup
            ? buildDisplaynameTextField()
            : const SizedBox.shrink(),
        _authMode == AuthMode.signin
            ? underPasswordRow()
            : const VerticalGap.large(),
        const VerticalGap.small(),
        submitButton(),
        const VerticalGap.small(),
        switchAuthModeButton(),
      ],
    );
  }

  // builds the section before the teftfields
  Column buildLogoHeaderIntrotext(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RoundedLogo(radius: context.appSpacing.verticalXxl),
        const VerticalGap.custom(40),
        AppText.heading2(
          _authMode == AuthMode.signin
              ? 'Sign In'
              : _authMode == AuthMode.signup
              ? 'Sign Up'
              : 'Reset Password',
          context: context,
        ),
        const VerticalGap.tiny(),
        AppText.bodySmall(
          _authMode == AuthMode.signin
              ? 'Sign in with your email and password.'
              : _authMode == AuthMode.signup
              ? 'Sign up with your email, a password and displayname.'
              : 'Enter your email adress\nto recieve further instructions.',
          context: context,
        ),
        const VerticalGap.large(),
      ],
    );
  }

  // email textfield
  TextField buildEmailTextField() {
    return TextField(
      controller: emailController,
      keyboardType: TextInputType.emailAddress,
      decoration: const InputDecoration(
        labelText: 'Email',
        suffixIcon: SizedBox(
          width: 45,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Padding(
                padding: EdgeInsets.only(right: 8.0),
                child: Icon(Icons.email),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // password textfield
  TextField buildPasswordTextField() {
    final textColor = context.appColors.textPrimary;
    return TextField(
      controller: passwordController,
      keyboardType: TextInputType.text,
      decoration: InputDecoration(
        labelText: 'Password',
        suffixIcon: SizedBox(
          width: 90,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: isObscure ? 'Show password' : 'Hide password',
                onPressed: _viewPassword,
                icon: Icon(
                  isObscure ? Icons.visibility_off : Icons.visibility,
                  color: textColor,
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: 8.0),
                child: Icon(Icons.lock),
              ),
            ],
          ),
        ),
      ),
      obscureText: isObscure ? true : false,
    );
  }

  // displayname textfield
  Widget buildDisplaynameTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const VerticalGap.small(),
        TextField(
          controller: displaynameController,
          maxLength: 15,
          keyboardType: TextInputType.name,
          decoration: const InputDecoration(
            labelText: 'Displayname',
            suffixIcon: SizedBox(
              width: 45,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Padding(
                    padding: EdgeInsets.only(right: 8.0),
                    child: Icon(Icons.person),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // button for switching authmode
  AppButton switchAuthModeButton() {
    return AppButton.text(
      label: _authMode == AuthMode.signin
          ? 'New user? Sign up here'
          : 'Allready a user? Sign In here',
      onPressed: _switchAuthMode,
    );
  }

  // button for submitting
  Widget submitButton() {
    return SizedBox(
      width: double.infinity,
      child: AppButton.primary(
        label: _authMode == AuthMode.signin ? 'Sign In' : 'Complete',
        onPressed: () => _submit(),
        isLoading: isLoading,
      ),
    );
  }

  // the row under the passwordTextField
  SizedBox underPasswordRow() {
    return SizedBox(
      height: 50,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (_authMode == AuthMode.signin)
            AppButton.text(
              label: 'Forgot Password',
              onPressed: () {
                setState(() {
                  _authMode = AuthMode.resetPassword;
                });
              },
            ),
        ],
      ),
    );
  }
}
