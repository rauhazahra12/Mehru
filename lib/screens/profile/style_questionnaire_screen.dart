import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/style_preferences.dart';
import '../../providers/auth_provider.dart';
import '../../providers/profile_provider.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/mehru_header.dart';
import '../../widgets/mehru_status_banner.dart';

/// Optional Personal Style Questionnaire saved privately to
/// `users/{uid}/style_profile/preferences` for Gul's future styling guidance.
class StyleQuestionnaireScreen extends StatefulWidget {
  const StyleQuestionnaireScreen({
    super.key,
    this.isPostRegistration = false,
    this.onFinished,
  });

  final bool isPostRegistration;
  final VoidCallback? onFinished;

  @override
  State<StyleQuestionnaireScreen> createState() =>
      _StyleQuestionnaireScreenState();
}

class _StyleQuestionnaireScreenState extends State<StyleQuestionnaireScreen> {
  final _notesController = TextEditingController();
  final _currencyFormat = NumberFormat('#,##0');

  late Set<String> _occasions;
  late Set<String> _categories;
  late Set<String> _colors;
  late Set<String> _styles;
  late Set<String> _fits;
  late Set<String> _fabrics;
  String? _coverage;
  RangeValues _budgetRange = const RangeValues(3000, 20000);
  bool _gulConsent = true;

  @override
  void initState() {
    super.initState();
    _syncFromProvider(context.read<ProfileProvider>().stylePreferences);
  }

  void _syncFromProvider(StylePreferences? prefs) {
    _occasions = {...(prefs?.occasions ?? const <String>[])};
    _categories = {...(prefs?.categories ?? const <String>[])};
    _colors = {...(prefs?.colors ?? const <String>[])};
    _styles = {...(prefs?.styles ?? const <String>[])};
    _fits = {...(prefs?.preferredFits ?? const <String>[])};
    _fabrics = {...(prefs?.preferredFabrics ?? const <String>[])};
    _coverage = prefs?.coveragePreference;
    final minB = (prefs?.minBudgetPkr ?? 3000).clamp(1500, 50000).toDouble();
    final maxB = (prefs?.maxBudgetPkr ?? 20000).clamp(minB, 50000).toDouble();
    _budgetRange = RangeValues(minB, maxB);
    _gulConsent = prefs?.gulConsent ?? true;
    _notesController.text = prefs?.stylingNotes ?? '';
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  void _toggle(Set<String> target, String value) {
    setState(() {
      if (target.contains(value)) {
        target.remove(value);
      } else {
        target.add(value);
      }
    });
  }

  Future<void> _save({bool skipped = false}) async {
    final uid = context.read<AuthProvider>().firebaseUser?.uid;
    if (uid == null) return;

    final prefs = skipped
        ? const StylePreferences(skipped: true, gulConsent: false)
        : StylePreferences(
            occasions: _occasions.toList(),
            categories: _categories.toList(),
            colors: _colors.toList(),
            styles: _styles.toList(),
            preferredFits: _fits.toList(),
            preferredFabrics: _fabrics.toList(),
            minBudgetPkr: _budgetRange.start.round(),
            maxBudgetPkr: _budgetRange.end.round(),
            coveragePreference: _coverage,
            stylingNotes: _notesController.text.trim().isEmpty
                ? null
                : _notesController.text.trim(),
            gulConsent: _gulConsent,
            skipped: false,
          );

    final ok = await context
        .read<ProfileProvider>()
        .saveStylePreferences(uid, prefs);
    if (ok && mounted) {
      if (widget.onFinished != null) {
        widget.onFinished!();
      } else {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _reset() async {
    final uid = context.read<AuthProvider>().firebaseUser?.uid;
    if (uid == null) return;
    final ok = await context.read<ProfileProvider>().resetStylePreferences(uid);
    if (ok && mounted) {
      setState(() => _syncFromProvider(null));
    }
  }

  @override
  Widget build(BuildContext context) {
    final profileProv = context.watch<ProfileProvider>();

    return Scaffold(
      backgroundColor: MehruColors.ivory,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (!widget.isPostRegistration)
                    IconButton(
                      onPressed: () {
                        profileProv.clearMessages();
                        Navigator.of(context).maybePop();
                      },
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints(minWidth: 40, minHeight: 40),
                      alignment: Alignment.centerLeft,
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  Row(
                    children: [
                      if (profileProv.stylePreferences != null)
                        TextButton(
                          onPressed: profileProv.isLoading ? null : _reset,
                          child: Text(
                            'Reset',
                            style: MehruTypography.bodyMedium(
                              color: MehruColors.error,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: profileProv.isLoading
                            ? null
                            : () => _save(skipped: true),
                        child: Text(
                          'Skip',
                          style: MehruTypography.bodyMedium(
                            color: MehruColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const MehruHeader(
                eyebrow: 'M E H R U  /  S T Y L E   E D I T',
                title: 'Your occasionwear taste.',
                subtitle:
                    'Select what speaks to you. Optional preferences help tailor your discovery and Gul styling.',
              ),
              const SizedBox(height: 20),
              if (profileProv.errorMessage != null) ...[
                MehruStatusBanner(
                  message: profileProv.errorMessage!,
                  type: MehruBannerType.error,
                  onDismiss: profileProv.clearMessages,
                ),
                const SizedBox(height: 16),
              ],
              _SectionTitle('Preferred Occasions'),
              _ChipGrid(
                options: AppConstants.styleOccasions,
                selected: _occasions,
                onTap: (v) => _toggle(_occasions, v),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Outfit Categories'),
              _ChipGrid(
                options: AppConstants.outfitCategories,
                selected: _categories,
                onTap: (v) => _toggle(_categories, v),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Preferred Colours'),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: AppConstants.styleColorSwatches.entries.map((entry) {
                  final isSelected = _colors.contains(entry.key);
                  final swatchColor = Color(entry.value);
                  return GestureDetector(
                    onTap: () => _toggle(_colors, entry.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? MehruColors.blushLight
                            : MehruColors.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: isSelected
                              ? MehruColors.wine
                              : MehruColors.beige,
                          width: isSelected ? 1.4 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: swatchColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: MehruColors.beigeDark,
                                width: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            entry.key,
                            style: MehruTypography.bodyMedium(
                              color: isSelected
                                  ? MehruColors.wine
                                  : MehruColors.textPrimary,
                            ).copyWith(
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Style Aesthetic'),
              _ChipGrid(
                options: AppConstants.styleAesthetics,
                selected: _styles,
                onTap: (v) => _toggle(_styles, v),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Preferred Fit'),
              _ChipGrid(
                options: AppConstants.preferredFits,
                selected: _fits,
                onTap: (v) => _toggle(_fits, v),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Preferred Fabrics'),
              _ChipGrid(
                options: AppConstants.preferredFabrics,
                selected: _fabrics,
                onTap: (v) => _toggle(_fabrics, v),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Coverage Preference'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AppConstants.coveragePreferences.map((option) {
                  final selected = _coverage == option;
                  return ChoiceChip(
                    label: Text(option),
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
                    ),
                    onSelected: (_) {
                      setState(() {
                        _coverage = selected ? null : option;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Rental Budget (PKR)'),
              MehruCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'PKR ${_currencyFormat.format(_budgetRange.start.round())}',
                          style: MehruTypography.titleMedium(
                            color: MehruColors.wine,
                          ),
                        ),
                        Text(
                          'to PKR ${_currencyFormat.format(_budgetRange.end.round())}',
                          style: MehruTypography.titleMedium(
                            color: MehruColors.wine,
                          ),
                        ),
                      ],
                    ),
                    RangeSlider(
                      values: _budgetRange,
                      min: 1500,
                      max: 50000,
                      divisions: 97,
                      activeColor: MehruColors.wine,
                      inactiveColor: MehruColors.beige,
                      onChanged: (values) {
                        setState(() => _budgetRange = values);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              _SectionTitle('Styling Notes (Optional)'),
              TextField(
                controller: _notesController,
                maxLines: 3,
                style: MehruTypography.bodyLarge(color: MehruColors.textPrimary),
                decoration: const InputDecoration(
                  hintText:
                      'e.g. Prefer lighter dupattas, avoid heavy gota on sleeves...',
                ),
              ),
              const SizedBox(height: 20),
              MehruCard(
                backgroundColor: MehruColors.surfaceWarm,
                borderColor: MehruColors.blush,
                child: Row(
                  children: [
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: MehruColors.wine,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Let Gul remember these preferences',
                            style: MehruTypography.titleMedium(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Used only for your personal styling recommendations.',
                            style: MehruTypography.bodySmall(),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: _gulConsent,
                      activeTrackColor: MehruColors.wine,
                      onChanged: (val) => setState(() => _gulConsent = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              MehruButton(
                label: 'Save style preferences',
                isLoading: profileProv.isLoading,
                onPressed: () => _save(skipped: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text.toUpperCase(),
        style: MehruTypography.fieldLabel(),
      ),
    );
  }
}

class _ChipGrid extends StatelessWidget {
  const _ChipGrid({
    required this.options,
    required this.selected,
    required this.onTap,
  });

  final List<String> options;
  final Set<String> selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final isSelected = selected.contains(option);
        return FilterChip(
          label: Text(option),
          selected: isSelected,
          selectedColor: MehruColors.blushLight,
          backgroundColor: MehruColors.surface,
          checkmarkColor: MehruColors.wine,
          side: BorderSide(
            color: isSelected ? MehruColors.wine : MehruColors.beige,
          ),
          labelStyle: MehruTypography.bodyMedium(
            color: isSelected ? MehruColors.wine : MehruColors.textPrimary,
          ).copyWith(
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
          ),
          onSelected: (_) => onTap(option),
        );
      }).toList(),
    );
  }
}
