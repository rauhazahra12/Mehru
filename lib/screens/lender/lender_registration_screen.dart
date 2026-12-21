import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/validators.dart';
import '../../models/lender_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/lender_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';
import '../../widgets/mehru_text_field.dart';

/// Lender registration (or storefront editing) for both Individual Outfit Owners
/// and Boutiques using the unified lender architecture.
class LenderRegistrationScreen extends StatefulWidget {
  const LenderRegistrationScreen({
    super.key,
    this.isEditing = false,
  });

  final bool isEditing;

  @override
  State<LenderRegistrationScreen> createState() =>
      _LenderRegistrationScreenState();
}

class _LenderRegistrationScreenState extends State<LenderRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  late LenderType _lenderType;
  String? _selectedCity;
  int _cleaningDays = 2;
  bool _acceptedTerms = false;
  bool _showTermsError = false;

  late final TextEditingController _storefrontNameCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _logoUrlCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _instructionsCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _generalTermsCtrl;
  late final TextEditingController _alterationCtrl;
  late final TextEditingController _lateReturnCtrl;
  late final TextEditingController _damageCtrl;
  late final TextEditingController _missingAccessoryCtrl;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    final existing = context.read<LenderProvider>().lenderProfile;
    final existingPrivate = context.read<LenderProvider>().privateContact;
    final userProfile = auth.userProfile;

    _lenderType = existing?.lenderType ?? LenderType.individual;
    final initialCity = existing?.city ?? userProfile?.city;
    if (initialCity != null &&
        AppConstants.pakistaniCities.contains(initialCity)) {
      _selectedCity = initialCity;
    }
    _cleaningDays = existing?.cleaningPrepDays ?? 2;
    _acceptedTerms = widget.isEditing;

    _storefrontNameCtrl = TextEditingController(
      text: existing?.storefrontName ??
          (widget.isEditing ? '' : (userProfile?.fullName ?? '')),
    );
    _descriptionCtrl = TextEditingController(
      text: existing?.description ?? '',
    );
    _contactCtrl = TextEditingController(
      text: existingPrivate?.contactNumber ?? (userProfile?.phoneNumber ?? ''),
    );
    _logoUrlCtrl = TextEditingController(text: existing?.logoUrl ?? '');
    _addressCtrl = TextEditingController(
      text: existingPrivate?.collectionAddress ?? '',
    );
    _instructionsCtrl = TextEditingController(
      text: existingPrivate?.collectionInstructions ?? '',
    );
    _hoursCtrl = TextEditingController(
      text: existing?.collectionHours ?? 'Tue–Sun, 11:00 AM – 7:00 PM',
    );
    _generalTermsCtrl = TextEditingController(
      text: existing?.generalRentalTerms ??
          'Standard 3-day rental window. Outfits must be returned in the same condition without permanent alterations.',
    );
    _alterationCtrl = TextEditingController(
      text: existing?.alterationPolicy ??
          'Temporary hand-tacking only; no cutting or permanent stitching.',
    );
    _lateReturnCtrl = TextEditingController(
      text: existing?.lateReturnPolicy ??
          'Daily late fee applies per overdue day beyond the agreed return date.',
    );
    _damageCtrl = TextEditingController(
      text: existing?.damagePolicy ??
          'Repairable minor wear is covered; major tears or stains are assessed using handover evidence.',
    );
    _missingAccessoryCtrl = TextEditingController(
      text: existing?.missingAccessoryPolicy ??
          'Missing dupattas, belts, or pouches are charged at replacement value.',
    );
  }

  @override
  void dispose() {
    _storefrontNameCtrl.dispose();
    _descriptionCtrl.dispose();
    _contactCtrl.dispose();
    _logoUrlCtrl.dispose();
    _addressCtrl.dispose();
    _instructionsCtrl.dispose();
    _hoursCtrl.dispose();
    _generalTermsCtrl.dispose();
    _alterationCtrl.dispose();
    _lateReturnCtrl.dispose();
    _damageCtrl.dispose();
    _missingAccessoryCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState?.validate() ?? false;
    setState(() => _showTermsError = !widget.isEditing && !_acceptedTerms);
    if (!valid || _selectedCity == null) return;
    if (!widget.isEditing && !_acceptedTerms) return;

    final auth = context.read<AuthProvider>();
    final user = auth.firebaseUser;
    final userProfile = auth.userProfile;
    if (user == null ||
        !user.emailVerified ||
        !(userProfile?.profileCompleted ?? false)) {
      return;
    }

    final logoText = _logoUrlCtrl.text.trim();
    final profile = LenderProfile(
      uid: user.uid,
      lenderType: _lenderType,
      storefrontName: _storefrontNameCtrl.text.trim(),
      description: _descriptionCtrl.text.trim(),
      city: _selectedCity!,
      logoUrl: logoText.isEmpty ? null : logoText,
      collectionHours: _hoursCtrl.text.trim(),
      generalRentalTerms: _generalTermsCtrl.text.trim(),
      cleaningPrepDays: _cleaningDays,
      alterationPolicy: _alterationCtrl.text.trim(),
      lateReturnPolicy: _lateReturnCtrl.text.trim(),
      damagePolicy: _damageCtrl.text.trim(),
      missingAccessoryPolicy: _missingAccessoryCtrl.text.trim(),
    );

    final privateContact = LenderPrivateContact(
      uid: user.uid,
      contactNumber: Validators.normalizePakistaniPhone(_contactCtrl.text),
      collectionAddress: _addressCtrl.text.trim(),
      collectionInstructions: _instructionsCtrl.text.trim(),
    );

    final lenderProv = context.read<LenderProvider>();
    final ok = widget.isEditing
        ? await lenderProv.updateStorefront(
            profile: profile,
            privateContact: privateContact,
          )
        : await lenderProv.registerLender(
            profile: profile,
            privateContact: privateContact,
          );

    if (ok && mounted) {
      await auth.refreshUserProfile();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    }
  }

  void _showLenderTermsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MehruColors.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('M E H R U  /  L E N D E R', style: MehruTypography.eyebrow()),
              const SizedBox(height: 6),
              Text('Lender Terms', style: MehruTypography.headlineMedium()),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              Text(
                AppConstants.lenderTermsText,
                style: MehruTypography.bodyMedium(
                  color: MehruColors.textPrimary,
                ),
              ),
              const SizedBox(height: 16),
              MehruButton(
                label: 'Close',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final lenderProv = context.watch<LenderProvider>();
    final emailVerified = auth.firebaseUser?.emailVerified ?? false;
    final profileCompleted = auth.userProfile?.profileCompleted ?? false;
    final eligible = emailVerified && profileCompleted;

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
                  eyebrow: 'M E H R U  /  L E N D E R   S E T U P',
                  title: widget.isEditing
                      ? 'Edit storefront.'
                      : 'Become a lender.',
                  subtitle: widget.isEditing
                      ? 'Update your public storefront and rental policies.'
                      : 'Individual owners and boutiques use the same lender architecture. No admin approval or CNIC is required.',
                  showBackButton: true,
                  onBack: () {
                    lenderProv.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 20),
                if (!eligible) ...[
                  const MehruStatusBanner(
                    type: MehruBannerType.warning,
                    message:
                        'A verified email address and completed personal profile are required before activating Lender mode.',
                  ),
                  const SizedBox(height: 16),
                ],
                if (lenderProv.errorMessage != null) ...[
                  MehruStatusBanner(
                    message: lenderProv.errorMessage!,
                    type: MehruBannerType.error,
                    onDismiss: lenderProv.clearMessages,
                  ),
                  const SizedBox(height: 16),
                ],
                Text('LENDER TYPE', style: MehruTypography.fieldLabel()),
                const SizedBox(height: 10),
                ...LenderType.values.map((type) {
                  final selected = _lenderType == type;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: MehruCard(
                      onTap: () => setState(() => _lenderType = type),
                      backgroundColor: selected
                          ? MehruColors.blushLight
                          : MehruColors.surface,
                      borderColor:
                          selected ? MehruColors.wine : MehruColors.beige,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            type == LenderType.individual
                                ? Icons.checkroom_outlined
                                : Icons.storefront_outlined,
                            color: MehruColors.wine,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  type.title,
                                  style: MehruTypography.titleMedium(),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  type.subtitle,
                                  style: MehruTypography.bodySmall(),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected
                                ? MehruColors.wine
                                : MehruColors.beigeDark,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 12),
                MehruTextField(
                  label: 'Storefront Name',
                  controller: _storefrontNameCtrl,
                  hintText: _lenderType == LenderType.boutique
                      ? 'e.g. Studio Zari'
                      : 'e.g. Areeba’s Wardrobe',
                  validator: Validators.validateFullName,
                  textCapitalization: TextCapitalization.words,
                ),
                const SizedBox(height: 16),
                _MultilineField(
                  label: 'Storefront Description',
                  controller: _descriptionCtrl,
                  hint: 'Describe your collection, speciality, or styling focus.',
                  validator: (v) => (v == null || v.trim().length < 10)
                      ? 'Please write a short description (at least 10 characters).'
                      : null,
                ),
                const SizedBox(height: 16),
                Text('CITY', style: MehruTypography.fieldLabel()),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _selectedCity,
                  decoration: const InputDecoration(
                    hintText: 'Select your city',
                  ),
                  dropdownColor: MehruColors.surface,
                  items: AppConstants.pakistaniCities
                      .map(
                        (c) => DropdownMenuItem(value: c, child: Text(c)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedCity = v),
                ),
                const SizedBox(height: 16),
                MehruTextField(
                  label: 'Logo URL (Optional)',
                  controller: _logoUrlCtrl,
                  hintText: 'https://... (initials monogram used if blank)',
                  keyboardType: TextInputType.url,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return null;
                    if (!t.startsWith('https://')) {
                      return 'Enter a valid HTTPS URL or leave blank.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 22),
                Text(
                  'PRIVATE COLLECTION DETAILS (RESTRICTED)',
                  style: MehruTypography.fieldLabel(),
                ),
                const SizedBox(height: 6),
                Text(
                  'Exact address and contact number are kept private and never shown on your public storefront.',
                  style: MehruTypography.bodySmall(),
                ),
                const SizedBox(height: 12),
                MehruTextField(
                  label: 'Private Contact Number',
                  controller: _contactCtrl,
                  validator: Validators.validatePakistaniPhone,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 16),
                _MultilineField(
                  label: 'Collection Address',
                  controller: _addressCtrl,
                  hint: 'Street / sector / studio address for physical handover',
                  validator: (v) => (v == null || v.trim().length < 6)
                      ? 'Please enter a collection address.'
                      : null,
                ),
                const SizedBox(height: 16),
                _MultilineField(
                  label: 'Collection Instructions',
                  controller: _instructionsCtrl,
                  hint: 'e.g. Message 30 mins prior; fitting available on request.',
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please add brief collection instructions.'
                      : null,
                ),
                const SizedBox(height: 16),
                MehruTextField(
                  label: 'Preferred Collection & Return Hours',
                  controller: _hoursCtrl,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please specify preferred hours.'
                      : null,
                ),
                const SizedBox(height: 22),
                Text(
                  'RENTAL POLICIES',
                  style: MehruTypography.fieldLabel(),
                ),
                const SizedBox(height: 12),
                MehruCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cleaning & Prep Buffer',
                              style: MehruTypography.titleMedium(),
                            ),
                            Text(
                              'Days reserved between bookings',
                              style: MehruTypography.bodySmall(),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            onPressed: _cleaningDays > 1
                                ? () => setState(() => _cleaningDays--)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(
                            '$_cleaningDays d',
                            style: MehruTypography.titleMedium(
                              color: MehruColors.wine,
                            ),
                          ),
                          IconButton(
                            onPressed: _cleaningDays < 14
                                ? () => setState(() => _cleaningDays++)
                                : null,
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _MultilineField(
                  label: 'General Rental Terms',
                  controller: _generalTermsCtrl,
                  validator: _nonEmpty('Enter general rental terms.'),
                ),
                const SizedBox(height: 14),
                _MultilineField(
                  label: 'Alteration Policy',
                  controller: _alterationCtrl,
                  validator: _nonEmpty('Enter an alteration policy.'),
                ),
                const SizedBox(height: 14),
                _MultilineField(
                  label: 'Late-Return Policy',
                  controller: _lateReturnCtrl,
                  validator: _nonEmpty('Enter a late-return policy.'),
                ),
                const SizedBox(height: 14),
                _MultilineField(
                  label: 'Damage Policy',
                  controller: _damageCtrl,
                  validator: _nonEmpty('Enter a damage policy.'),
                ),
                const SizedBox(height: 14),
                _MultilineField(
                  label: 'Missing Accessory Policy',
                  controller: _missingAccessoryCtrl,
                  validator: _nonEmpty('Enter a missing accessory policy.'),
                ),
                if (!widget.isEditing) ...[
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _acceptedTerms,
                          onChanged: (v) {
                            setState(() {
                              _acceptedTerms = v ?? false;
                              if (_acceptedTerms) _showTermsError = false;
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
                              const TextSpan(text: 'I accept the '),
                              TextSpan(
                                text: 'Mehru Lender Terms',
                                style: MehruTypography.bodySmall(
                                  color: MehruColors.wine,
                                ).copyWith(
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                ),
                                recognizer: TapGestureRecognizer()
                                  ..onTap = _showLenderTermsSheet,
                              ),
                              const TextSpan(
                                text:
                                    ' including 15% rental commission and evidence-based handover standards.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_showTermsError) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Please accept the Mehru Lender Terms to activate.',
                      style: MehruTypography.bodySmall(color: MehruColors.error),
                    ),
                  ],
                ],
                const SizedBox(height: 26),
                MehruButton(
                  label: widget.isEditing
                      ? 'Save storefront changes'
                      : 'Activate Lender Mode',
                  isLoading: lenderProv.isLoading,
                  onPressed: eligible ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String? Function(String?) _nonEmpty(String msg) {
    return (v) => (v == null || v.trim().isEmpty) ? msg : null;
  }
}

class _MultilineField extends StatelessWidget {
  const _MultilineField({
    required this.label,
    required this.controller,
    this.hint,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: MehruTypography.fieldLabel()),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          validator: validator,
          maxLines: 3,
          minLines: 2,
          style: MehruTypography.bodyLarge(color: MehruColors.textPrimary),
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
