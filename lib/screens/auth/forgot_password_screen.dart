import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Allows users to request a real Firebase password reset email.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await context
        .read<AuthProvider>()
        .sendPasswordReset(_emailController.text.trim());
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
                  eyebrow: 'M E H R U  /  R E C O V E R   A C C E S S',
                  title: 'Reset password.',
                  subtitle:
                      'Enter your account email and we will send you a Firebase password reset link.',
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
                if (auth.infoMessage != null) ...[
                  MehruStatusBanner(
                    message: auth.infoMessage!,
                    type: MehruBannerType.success,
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
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 26),
                MehruButton(
                  label: 'Send reset link',
                  isLoading: auth.isLoading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
