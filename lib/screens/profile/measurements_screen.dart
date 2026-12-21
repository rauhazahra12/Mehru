import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/user_measurements.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';

/// Private measurements screen supporting inches & centimetres with
/// consistent unit conversion, validation, guidance, save, edit, and delete.
class MeasurementsScreen extends StatefulWidget {
  const MeasurementsScreen({super.key});

  @override
  State<MeasurementsScreen> createState() => _MeasurementsScreenState();
}

class _MeasurementsScreenState extends State<MeasurementsScreen> {
  final _formKey = GlobalKey<FormState>();

  late MeasurementUnit _unit;
  String? _standardSize;

  final _heightCtrl = TextEditingController();
  final _bustCtrl = TextEditingController();
  final _waistCtrl = TextEditingController();
  final _hipsCtrl = TextEditingController();
  final _shoulderCtrl = TextEditingController();
  final _sleeveCtrl = TextEditingController();
  final _lengthCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final existing = context.read<ProfileProvider>().measurements;
    _unit = existing?.unit ?? MeasurementUnit.inches;
    _standardSize = existing?.standardSize;
    _populateFields(existing);
  }

  void _populateFields(UserMeasurements? m) {
    _heightCtrl.text = _fmt(m?.height);
    _bustCtrl.text = _fmt(m?.bust);
    _waistCtrl.text = _fmt(m?.waist);
    _hipsCtrl.text = _fmt(m?.hips);
    _shoulderCtrl.text = _fmt(m?.shoulderWidth);
    _sleeveCtrl.text = _fmt(m?.sleeveLength);
    _lengthCtrl.text = _fmt(m?.outfitLength);
  }

  String _fmt(double? value) {
    if (value == null) return '';
    return value % 1 == 0 ? value.toInt().toString() : value.toStringAsFixed(1);
  }

  double? _parse(TextEditingController c) {
    final trimmed = c.text.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  void _switchUnit(MeasurementUnit newUnit) {
    if (newUnit == _unit) return;
    final controllers = [
      _heightCtrl,
      _bustCtrl,
      _waistCtrl,
      _hipsCtrl,
      _shoulderCtrl,
      _sleeveCtrl,
      _lengthCtrl,
    ];
    for (final ctrl in controllers) {
      final parsed = _parse(ctrl);
      if (parsed != null) {
        final converted = UserMeasurements.convertValue(
          parsed,
          from: _unit,
          to: newUnit,
        );
        ctrl.text = _fmt(converted);
      }
    }
    setState(() => _unit = newUnit);
  }

  String? _validateOptionalNumber(
    String? raw, {
    required double minInches,
    required double maxInches,
    required String label,
  }) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final val = double.tryParse(trimmed);
    if (val == null || val <= 0) {
      return 'Enter a valid number for $label.';
    }
    final inInches = _unit == MeasurementUnit.inches
        ? val
        : val / UserMeasurements.cmPerInch;
    if (inInches < minInches || inInches > maxInches) {
      final minDisp = _unit == MeasurementUnit.inches
          ? minInches
          : (minInches * UserMeasurements.cmPerInch).round();
      final maxDisp = _unit == MeasurementUnit.inches
          ? maxInches
          : (maxInches * UserMeasurements.cmPerInch).round();
      return '$label should be between $minDisp and $maxDisp ${_unit.shortLabel}.';
    }
    return null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final uid = context.read<AuthProvider>().firebaseUser?.uid;
    if (uid == null) return;

    final measurements = UserMeasurements(
      unit: _unit,
      height: _parse(_heightCtrl),
      bust: _parse(_bustCtrl),
      waist: _parse(_waistCtrl),
      hips: _parse(_hipsCtrl),
      shoulderWidth: _parse(_shoulderCtrl),
      sleeveLength: _parse(_sleeveCtrl),
      outfitLength: _parse(_lengthCtrl),
      standardSize: _standardSize,
    );

    final ok = await context
        .read<ProfileProvider>()
        .saveMeasurements(uid, measurements);
    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _delete() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: MehruColors.ivory,
        title: Text(
          'Delete measurements?',
          style: MehruTypography.headlineMedium(),
        ),
        content: Text(
          'Your saved measurements will be removed from your private profile.',
          style: MehruTypography.bodyMedium(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: MehruTypography.button(color: MehruColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    final uid = context.read<AuthProvider>().firebaseUser?.uid;
    if (uid == null) return;

    final ok = await context.read<ProfileProvider>().deleteMeasurements(uid);
    if (ok && mounted) {
      _populateFields(null);
      setState(() => _standardSize = null);
    }
  }

  @override
  void dispose() {
    _heightCtrl.dispose();
    _bustCtrl.dispose();
    _waistCtrl.dispose();
    _hipsCtrl.dispose();
    _shoulderCtrl.dispose();
    _sleeveCtrl.dispose();
    _lengthCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileProv = context.watch<ProfileProvider>();
    final hasSaved = profileProv.measurements != null;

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
                  eyebrow: 'M E H R U  /  P R I V A T E   F I T',
                  title: 'My measurements.',
                  subtitle:
                      'All fields are optional and kept private for fit compatibility and Gul styling.',
                  showBackButton: true,
                  onBack: () {
                    profileProv.clearMessages();
                    Navigator.of(context).maybePop();
                  },
                ),
                const SizedBox(height: 18),
                if (profileProv.errorMessage != null) ...[
                  MehruStatusBanner(
                    message: profileProv.errorMessage!,
                    type: MehruBannerType.error,
                    onDismiss: profileProv.clearMessages,
                  ),
                  const SizedBox(height: 14),
                ],
                MehruCard(
                  backgroundColor: MehruColors.surfaceWarm,
                  borderColor: MehruColors.blush,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.straighten_rounded,
                        size: 18,
                        color: MehruColors.wine,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Measure comfortably over light clothing without pulling the tape tight. Switch units anytime — values convert automatically.',
                          style: MehruTypography.bodySmall(
                            color: MehruColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'MEASUREMENT UNIT',
                      style: MehruTypography.fieldLabel(),
                    ),
                    SegmentedButton<MeasurementUnit>(
                      segments: const [
                        ButtonSegment(
                          value: MeasurementUnit.inches,
                          label: Text('Inches'),
                        ),
                        ButtonSegment(
                          value: MeasurementUnit.centimetres,
                          label: Text('cm'),
                        ),
                      ],
                      selected: {_unit},
                      style: ButtonStyle(
                        backgroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return MehruColors.wine;
                          }
                          return MehruColors.surface;
                        }),
                        foregroundColor:
                            WidgetStateProperty.resolveWith((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.white;
                          }
                          return MehruColors.textPrimary;
                        }),
                      ),
                      onSelectionChanged: (set) => _switchUnit(set.first),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'STANDARD CLOTHING SIZE',
                  style: MehruTypography.fieldLabel(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppConstants.standardClothingSizes.map((size) {
                    final selected = _standardSize == size;
                    return ChoiceChip(
                      label: Text(size),
                      selected: selected,
                      selectedColor: MehruColors.blushLight,
                      backgroundColor: MehruColors.surface,
                      side: BorderSide(
                        color: selected ? MehruColors.wine : MehruColors.beige,
                      ),
                      labelStyle: MehruTypography.bodyMedium(
                        color: selected
                            ? MehruColors.wine
                            : MehruColors.textPrimary,
                      ).copyWith(
                        fontWeight:
                            selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                      onSelected: (_) {
                        setState(() {
                          _standardSize = selected ? null : size;
                        });
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                _MeasurementInput(
                  label: 'Height (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 64' : 'e.g. 163',
                  controller: _heightCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 42,
                    maxInches: 88,
                    label: 'Height',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Bust / Chest (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 36' : 'e.g. 91',
                  controller: _bustCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 24,
                    maxInches: 65,
                    label: 'Bust/Chest',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Waist (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 29' : 'e.g. 74',
                  controller: _waistCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 18,
                    maxInches: 60,
                    label: 'Waist',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Hips (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 39' : 'e.g. 99',
                  controller: _hipsCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 26,
                    maxInches: 70,
                    label: 'Hips',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Shoulder Width (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 15' : 'e.g. 38',
                  controller: _shoulderCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 10,
                    maxInches: 28,
                    label: 'Shoulder width',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Sleeve Length (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 22' : 'e.g. 56',
                  controller: _sleeveCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 6,
                    maxInches: 36,
                    label: 'Sleeve length',
                  ),
                ),
                const SizedBox(height: 14),
                _MeasurementInput(
                  label: 'Preferred Outfit Length (${_unit.shortLabel})',
                  hint: _unit == MeasurementUnit.inches ? 'e.g. 44' : 'e.g. 112',
                  controller: _lengthCtrl,
                  validator: (v) => _validateOptionalNumber(
                    v,
                    minInches: 20,
                    maxInches: 72,
                    label: 'Outfit length',
                  ),
                ),
                const SizedBox(height: 26),
                MehruButton(
                  label: 'Save measurements',
                  isLoading: profileProv.isLoading,
                  onPressed: _save,
                ),
                if (hasSaved) ...[
                  const SizedBox(height: 12),
                  MehruButton(
                    label: 'Delete saved measurements',
                    variant: MehruButtonVariant.ghost,
                    onPressed: profileProv.isLoading ? null : _delete,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MeasurementInput extends StatelessWidget {
  const _MeasurementInput({
    required this.label,
    required this.hint,
    required this.controller,
    required this.validator,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final String? Function(String?) validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(), style: MehruTypography.fieldLabel()),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: MehruTypography.bodyLarge(color: MehruColors.textPrimary),
          decoration: InputDecoration(hintText: hint),
        ),
      ],
    );
  }
}
