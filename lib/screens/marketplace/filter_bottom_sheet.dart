import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_colors.dart';
import '../../core/theme/mehru_typography.dart';
import '../../models/marketplace_filter.dart';
import '../../widgets/mehru_button.dart';

/// Elegant filter & sort bottom sheet for Explore.
class FilterBottomSheet extends StatefulWidget {
  const FilterBottomSheet({
    super.key,
    required this.initialFilter,
  });

  final MarketplaceFilter initialFilter;

  static Future<MarketplaceFilter?> show(
    BuildContext context,
    MarketplaceFilter currentFilter,
  ) {
    return showModalBottomSheet<MarketplaceFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: MehruColors.ivory,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FilterBottomSheet(initialFilter: currentFilter),
    );
  }

  @override
  State<FilterBottomSheet> createState() => _FilterBottomSheetState();
}

class _FilterBottomSheetState extends State<FilterBottomSheet> {
  static final NumberFormat _pkr = NumberFormat('#,##0');

  late MarketplaceSort _sort;
  String? _occasion;
  String? _category;
  String? _city;
  String? _size;
  String? _color;
  String? _fabric;
  String? _condition;
  RangeValues _priceRange = const RangeValues(1000, 50000);
  bool _priceModified = false;

  @override
  void initState() {
    super.initState();
    final f = widget.initialFilter;
    _sort = f.sort;
    _occasion = f.occasion;
    _category = f.category;
    _city = f.city;
    _size = f.standardSize;
    _color = f.color;
    _fabric = f.fabric;
    _condition = f.condition;
    if (f.minPricePkr != null || f.maxPricePkr != null) {
      _priceModified = true;
      _priceRange = RangeValues(
        (f.minPricePkr ?? 1000).clamp(1000, 50000).toDouble(),
        (f.maxPricePkr ?? 50000).clamp(1000, 50000).toDouble(),
      );
    }
  }

  void _reset() {
    setState(() {
      _sort = MarketplaceSort.recommended;
      _occasion = null;
      _category = null;
      _city = null;
      _size = null;
      _color = null;
      _fabric = null;
      _condition = null;
      _priceRange = const RangeValues(1000, 50000);
      _priceModified = false;
    });
  }

  void _apply() {
    final result = MarketplaceFilter(
      searchQuery: widget.initialFilter.searchQuery,
      sort: _sort,
      occasion: _occasion,
      category: _category,
      city: _city,
      standardSize: _size,
      color: _color,
      fabric: _fabric,
      condition: _condition,
      minPricePkr: _priceModified ? _priceRange.start.round() : null,
      maxPricePkr: _priceModified ? _priceRange.end.round() : null,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.55,
      maxChildSize: 0.94,
      expand: false,
      builder: (context, scrollController) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: MehruColors.beigeDark,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'M E H R U  /  R E F I N E',
                          style: MehruTypography.eyebrow(),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Filters & Sort',
                          style: MehruTypography.headlineMedium(),
                        ),
                      ],
                    ),
                    TextButton(
                      onPressed: _reset,
                      child: Text(
                        'Reset filters',
                        style: MehruTypography.bodyMedium(
                          color: MehruColors.wine,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    children: [
                      _FilterLabel('Sort By'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: MarketplaceSort.values.map((s) {
                          final selected = _sort == s;
                          return ChoiceChip(
                            label: Text(s.label),
                            selected: selected,
                            selectedColor: MehruColors.blushLight,
                            backgroundColor: MehruColors.surface,
                            side: BorderSide(
                              color: selected
                                  ? MehruColors.wine
                                  : MehruColors.beige,
                            ),
                            labelStyle: MehruTypography.bodyMedium(
                              color: selected
                                  ? MehruColors.wine
                                  : MehruColors.textPrimary,
                            ),
                            onSelected: (_) => setState(() => _sort = s),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Occasion'),
                      _SingleChipSelector(
                        options: AppConstants.browseOccasions,
                        selectedValue: _occasion,
                        onSelected: (v) => setState(() => _occasion = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Category'),
                      _SingleChipSelector(
                        options: AppConstants.browseCategories,
                        selectedValue: _category,
                        onSelected: (v) => setState(() => _category = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('City'),
                      DropdownButtonFormField<String>(
                        initialValue: _city,
                        decoration: const InputDecoration(
                          hintText: 'All cities in Pakistan',
                        ),
                        dropdownColor: MehruColors.surface,
                        items: [
                          const DropdownMenuItem<String>(
                            value: null,
                            child: Text('All cities'),
                          ),
                          ...AppConstants.pakistaniCities.map(
                            (c) => DropdownMenuItem(value: c, child: Text(c)),
                          ),
                        ],
                        onChanged: (v) => setState(() => _city = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Standard Size'),
                      _SingleChipSelector(
                        options: AppConstants.standardClothingSizes,
                        selectedValue: _size,
                        onSelected: (v) => setState(() => _size = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Colour'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children:
                            AppConstants.styleColorSwatches.entries.map((e) {
                          final selected = _color == e.key;
                          return ChoiceChip(
                            avatar: CircleAvatar(
                              backgroundColor: Color(e.value),
                              radius: 7,
                            ),
                            label: Text(e.key),
                            selected: selected,
                            selectedColor: MehruColors.blushLight,
                            backgroundColor: MehruColors.surface,
                            side: BorderSide(
                              color: selected
                                  ? MehruColors.wine
                                  : MehruColors.beige,
                            ),
                            onSelected: (_) => setState(
                              () => _color = selected ? null : e.key,
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Fabric'),
                      _SingleChipSelector(
                        options: AppConstants.preferredFabrics,
                        selectedValue: _fabric,
                        onSelected: (v) => setState(() => _fabric = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Condition'),
                      _SingleChipSelector(
                        options: AppConstants.outfitConditions,
                        selectedValue: _condition,
                        onSelected: (v) => setState(() => _condition = v),
                      ),
                      const SizedBox(height: 20),
                      _FilterLabel('Rental Price Range (PKR)'),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'PKR ${_pkr.format(_priceRange.start.round())}',
                            style: MehruTypography.titleMedium(
                              color: MehruColors.wine,
                            ),
                          ),
                          Text(
                            'PKR ${_pkr.format(_priceRange.end.round())}',
                            style: MehruTypography.titleMedium(
                              color: MehruColors.wine,
                            ),
                          ),
                        ],
                      ),
                      RangeSlider(
                        values: _priceRange,
                        min: 1000,
                        max: 50000,
                        divisions: 49,
                        activeColor: MehruColors.wine,
                        inactiveColor: MehruColors.beige,
                        onChanged: (values) {
                          setState(() {
                            _priceRange = values;
                            _priceModified = true;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                MehruButton(
                  label: 'Apply Filters',
                  onPressed: _apply,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(text.toUpperCase(), style: MehruTypography.fieldLabel()),
    );
  }
}

class _SingleChipSelector extends StatelessWidget {
  const _SingleChipSelector({
    required this.options,
    required this.selectedValue,
    required this.onSelected,
  });

  final List<String> options;
  final String? selectedValue;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((option) {
        final selected = selectedValue == option;
        return ChoiceChip(
          label: Text(option),
          selected: selected,
          selectedColor: MehruColors.blushLight,
          backgroundColor: MehruColors.surface,
          side: BorderSide(
            color: selected ? MehruColors.wine : MehruColors.beige,
          ),
          labelStyle: MehruTypography.bodyMedium(
            color: selected ? MehruColors.wine : MehruColors.textPrimary,
          ),
          onSelected: (_) => onSelected(selected ? null : option),
        );
      }).toList(),
    );
  }
}
