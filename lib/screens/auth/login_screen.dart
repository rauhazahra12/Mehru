import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Login screen for existing Mehru members.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.onForgotPassword,
    required this.onSwitchToRegister,
  });

  final VoidCallback onForgotPassword;
  final VoidCallback onSwitchToRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>();
    final success = await auth.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    if (success && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MehruHeader(
                  eyebrow: 'M E H R U  /  M E M B E R   A C C E S S',
                  title: 'Welcome back.',
                  subtitle: 'Log in to pick up where you left off.',
                  showBackButton: true,
                  onBack: () {
                    auth.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 28),
                if (auth.errorMessage != null) ...[
                  MehruStatusBanner(
                    message: auth.errorMessage!,
                    type: MehruBannerType.error,
                    onDismiss: auth.clearMessages,
                  ),
                  const SizedBox(height: 20),
                ],
                MehruTextField(
                  label: 'Email Address',
                  controller: _emailController,
                  hintText: 'you@example.com',
                  validator: Validators.validateEmail,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 18),
                MehruTextField(
                  label: 'Password',
                  controller: _passwordController,
                  hintText: 'Enter your password',
                  validator: Validators.validateLoginPassword,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onFieldSubmitted: (_) => _submit(),
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () {
                            auth.clearMessages();
                            widget.onForgotPassword();
                          },
                    child: Text(
                      'Forgot password?',
                      style: MehruTypography.bodyMedium(color: MehruColors.wine),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                MehruButton(
                  label: 'Log in',
                  isLoading: auth.isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 18),
                Center(
                  child: TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () {
                            auth.clearMessages();
                            widget.onSwitchToRegister();
                          },
                    child: Text(
                      'New to Mehru? Create an account',
                      style: MehruTypography.bodyMedium(color: MehruColors.wine),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
