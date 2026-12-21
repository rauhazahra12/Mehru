import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Collects Full Name, Pakistani mobile number, and Pakistani city,
/// saving them to `users/{uid}` in Cloud Firestore.
class ProfileCompletionScreen extends StatefulWidget {
  const ProfileCompletionScreen({super.key});

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  String? _selectedCity;
  bool _showCityError = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final initialName = auth.userProfile?.fullName.isNotEmpty == true
        ? auth.userProfile!.fullName
        : (auth.firebaseUser?.displayName ?? '');
    _nameController = TextEditingController(text: initialName);
    _phoneController = TextEditingController(
      text: auth.userProfile?.phoneNumber ?? '',
    );
    final existingCity = auth.userProfile?.city;
    if (existingCity != null &&
        AppConstants.pakistaniCities.contains(existingCity)) {
      _selectedCity = existingCity;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final validForm = _formKey.currentState?.validate() ?? false;
    setState(() {
      _showCityError = _selectedCity == null;
    });
    if (!validForm || _selectedCity == null) return;

    final normalizedPhone =
        Validators.normalizePakistaniPhone(_phoneController.text);

    await context.read<AuthProvider>().completeProfile(
          fullName: _nameController.text.trim(),
          phoneNumber: normalizedPhone,
          city: _selectedCity!,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const MehruHeader(
                  eyebrow: 'M E H R U  /  T R U S T   P R O F I L E',
                  title: 'Complete your profile.',
                  subtitle:
                      'Your name, contact number, and city help coordinate safe in-person outfit collection and return.',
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
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 18),
                MehruTextField(
                  label: 'Pakistani Mobile Number',
                  controller: _phoneController,
                  hintText: '0300 1234567 or +92 300 1234567',
                  validator: Validators.validatePakistaniPhone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.done,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 6),
                Text(
                  'Used for rental coordination. Phone numbers are saved as contact info without SMS OTP.',
                  style: MehruTypography.bodySmall(),
                ),
                const SizedBox(height: 18),
                Text(
                  'CITY',
                  style: MehruTypography.fieldLabel(),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  decoration: InputDecoration(
                    hintText: 'Select your city in Pakistan',
                    errorText:
                        _showCityError ? 'Please select your city.' : null,
                  ),
                  dropdownColor: MehruColors.surface,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: MehruColors.textSecondary,
                  ),
                  items: AppConstants.pakistaniCities
                      .map(
                        (city) => DropdownMenuItem<String>(
                          value: city,
                          child: Text(
                            city,
                            style: MehruTypography.bodyLarge(
                              color: MehruColors.textPrimary,
                            ),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: auth.isLoading
                      ? null
                      : (value) {
                          setState(() {
                            _selectedCity = value;
                            _showCityError = false;
                          });
                        },
                ),
                const SizedBox(height: 28),
                MehruButton(
                  label: 'Save and continue',
                  isLoading: auth.isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextButton(
                    onPressed: auth.isLoading ? null : () => auth.signOut(),
                    child: Text(
                      'Sign out',
                      style: MehruTypography.bodyMedium(
                        color: MehruColors.textSecondary,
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
