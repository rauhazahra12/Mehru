import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/mehru_avatar.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Allows editing name, phone number, and city, retaining the initials-based
/// avatar until secure image uploading is implemented.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  String? _selectedCity;

  @override
  void initState() {
    super.initState();
    final profile = context.read<AuthProvider>().userProfile;
    _nameController = TextEditingController(text: profile?.fullName ?? '');
    _phoneController = TextEditingController(text: profile?.phoneNumber ?? '');
    if (profile?.city != null &&
        AppConstants.pakistaniCities.contains(profile!.city)) {
      _selectedCity = profile.city;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false) || _selectedCity == null) {
      return;
    }

    final existingPhotoUrl =
        context.read<AuthProvider>().userProfile?.profilePhotoUrl;
    final success = await context.read<AuthProvider>().updatePersonalProfile(
          fullName: _nameController.text.trim(),
          phoneNumber: Validators.normalizePakistaniPhone(_phoneController.text),
          city: _selectedCity!,
          profilePhotoUrl: existingPhotoUrl,
        );

    if (success && mounted) {
      Navigator.of(context).pop();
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
                  eyebrow: 'M E H R U  /  P E R S O N A L   D E T A I L S',
                  title: 'Edit profile.',
                  showBackButton: true,
                  onBack: () {
                    auth.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 20),
                Center(
                  child: Column(
                    children: [
                      MehruAvatar(
                        name: _nameController.text,
                        imageUrl: auth.userProfile?.profilePhotoUrl,
                        radius: 40,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Initials avatar is displayed until secure photo upload is added.',
                        style: MehruTypography.bodySmall(),
                      ),
                    ],
                  ),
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
                MehruTextField(
                  label: 'Full Name',
                  controller: _nameController,
                  validator: Validators.validateFullName,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 16),
                MehruTextField(
                  label: 'Pakistani Mobile Number',
                  controller: _phoneController,
                  validator: Validators.validatePakistaniPhone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  enabled: !auth.isLoading,
                ),
                const SizedBox(height: 16),
                Text('CITY', style: MehruTypography.fieldLabel()),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  decoration: const InputDecoration(
                    hintText: 'Select your city in Pakistan',
                  ),
                  dropdownColor: MehruColors.surface,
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
                      : (val) => setState(() => _selectedCity = val),
                ),
                const SizedBox(height: 28),
                MehruButton(
                  label: 'Save changes',
                  isLoading: auth.isLoading,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
