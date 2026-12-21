import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Allows authenticated users to update their password via Firebase reauthentication.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final auth = context.read<AuthProvider>();
    final success = await auth.changePassword(
      currentPassword: _currentController.text,
      newPassword: _newController.text,
    );

    if (success && mounted) {
      _currentController.clear();
      _newController.clear();
      _confirmController.clear();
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
                  eyebrow: 'M E H R U  /  S E C U R I T Y',
                  title: 'Change password.',
                  subtitle:
                      'Confirm your current password before choosing a new one.',
                  showBackButton: true,
                  onBack: () {
                    auth.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 22),
                if (auth.errorMessage != null) ...[
                  MehruStatusBanner(
                    message: auth.errorMessage!,
                    type: MehruBannerType.error,
                    onDismiss: auth.clearMessages,
                  ),
                  const SizedBox(height: 16),
                ],
                if (auth.infoMessage != null) ...[
                  MehruStatusBanner(
                    message: auth.infoMessage!,
                    type: MehruBannerType.success,
                    onDismiss: auth.clearMessages,
                  ),
                  const SizedBox(height: 16),
                ],
                MehruTextField(
                  label: 'Current Password',
                  controller: _currentController,
                  validator: Validators.validateLoginPassword,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 16),
                MehruTextField(
                  label: 'New Password',
                  controller: _newController,
                  hintText: 'At least 8 characters with a number',
                  validator: Validators.validatePassword,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 16),
                MehruTextField(
                  label: 'Confirm New Password',
                  controller: _confirmController,
                  validator: (val) => Validators.validateConfirmPassword(
                    val,
                    _newController.text,
                  ),
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 28),
                MehruButton(
                  label: 'Update password',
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
