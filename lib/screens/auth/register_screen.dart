import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_legal_sheet.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Registration screen: Full Name, Email, Password, Confirm Password,
/// and mandatory acceptance of Terms of Service & Privacy Policy.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, required this.onSwitchToLogin});

  final VoidCallback onSwitchToLogin;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _paymentPlatform = TextEditingController();
  final _paymentNumber = TextEditingController();

  bool _acceptedTerms = false;
  bool _showTermsError = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _paymentPlatform.dispose();
    _paymentNumber.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final isFormValid = _formKey.currentState?.validate() ?? false;
    setState(() {
      _showTermsError = !_acceptedTerms;
    });

    if (!isFormValid || !_acceptedTerms) return;

    final auth = context.read<AuthProvider>();
    final success = await auth.register(
      fullName: _nameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text,
      paymentPlatform: _paymentPlatform.text.trim(),
      paymentNumber: Validators.normalizePakistaniPhone(_paymentNumber.text),
    );

    if (success && mounted) {
      // Pop pushed auth route so AuthGate displays EmailVerificationScreen.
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
                  title: 'Make an entrance.',
                  subtitle: 'Create your Mehru account to rent or lend Pakistani occasionwear.',
                  showBackButton: true,
                  onBack: () {
                    auth.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 24),
                if (auth.errorMessage != null) ...[
                  MehruStatusBanner(
                    message: auth.errorMessage!,
                    type: MehruBannerType.error,
                    onDismiss: auth.clearMessages,
                  ),
                  const SizedBox(height: 20),
                ],
                MehruTextField(
                  label: 'Full Name',
                  controller: _nameController,
                  hintText: 'e.g. Areeba Khan',
                  validator: Validators.validateFullName,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.name],
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 18),
                MehruTextField(
                  label: 'Payment platform',
                  hintText: 'Easypaisa, JazzCash, NayaPay or SadaPay',
                  controller: _paymentPlatform,
                  validator: (value) =>
                      Validators.validatePaymentPlatform(value),
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 12),
                MehruTextField(
                  label: 'Payment account mobile number',
                  controller: _paymentNumber,
                  keyboardType: TextInputType.phone,
                  validator: Validators.validatePakistaniPhone,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 18),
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
                  hintText: 'At least 8 characters with a number',
                  validator: Validators.validatePassword,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 18),
                MehruTextField(
                  label: 'Confirm Password',
                  controller: _confirmPasswordController,
                  hintText: 'Re-enter your password',
                  validator: (val) => Validators.validateConfirmPassword(
                    val,
                    _passwordController.text,
                  ),
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        value: _acceptedTerms,
                        onChanged: auth.isLoading
                            ? null
                            : (val) {
                                setState(() {
                                  _acceptedTerms = val ?? false;
                                  if (_acceptedTerms) {
                                    _showTermsError = false;
                                  }
                                });
                              },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: MehruTypography.bodySmall(
                            color: MehruColors.textSecondary,
                          ),
                          children: [
                            const TextSpan(text: 'I agree to the '),
                            TextSpan(
                              text: 'Terms of Service',
                              style:
                                  MehruTypography.bodySmall(
                                    color: MehruColors.wine,
                                  ).copyWith(
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                  ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => MehruLegalSheet.show(
                                  context,
                                  LegalDocumentType.terms,
                                ),
                            ),
                            const TextSpan(text: ' and '),
                            TextSpan(
                              text: 'Privacy Policy',
                              style:
                                  MehruTypography.bodySmall(
                                    color: MehruColors.wine,
                                  ).copyWith(
                                    fontWeight: FontWeight.w600,
                                    decoration: TextDecoration.underline,
                                  ),
                              recognizer: TapGestureRecognizer()
                                ..onTap = () => MehruLegalSheet.show(
                                  context,
                                  LegalDocumentType.privacy,
                                ),
                            ),
                            const TextSpan(text: '.'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                if (_showTermsError) ...[
                  const SizedBox(height: 8),
                  Text(
                    'You must accept the Terms of Service and Privacy Policy to continue.',
                    style: MehruTypography.bodySmall(color: MehruColors.error),
                  ),
                ],
                const SizedBox(height: 26),
                MehruButton(
                  label: 'Create my account',
                  isLoading: auth.isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: auth.isLoading
                        ? null
                        : () {
                            auth.clearMessages();
                            widget.onSwitchToLogin();
                          },
                    child: Text(
                      'Already a member? Sign in',
                      style: MehruTypography.bodyMedium(
                        color: MehruColors.wine,
                      ),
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
