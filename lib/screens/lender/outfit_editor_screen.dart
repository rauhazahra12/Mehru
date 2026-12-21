import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/mehru_typography.dart';
import '../../core/utils/photo_format.dart';
import '../../models/lender_profile.dart';
import '../../models/outfit.dart';
import '../../models/rental_payment.dart';
import '../../models/rental_booking.dart';
import '../../models/user_measurements.dart';
import '../../providers/inventory_provider.dart';
import '../../repositories/inventory_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/rental_ui.dart';
import '../marketplace/outfit_preview_screen.dart';

class OutfitEditorScreen extends StatefulWidget {
  const OutfitEditorScreen({super.key, required this.lender, this.outfit});
  final LenderProfile lender;
  final Outfit? outfit;

  @override
  State<OutfitEditorScreen> createState() => _OutfitEditorScreenState();
}

class _Photo {
  _Photo(this.id, {this.url, this.bytes, this.contentType});
  final String id;
  final Uint8List? bytes;
  final String? contentType;
  String? url;
  double? progress;
  bool failed = false;
}

class _OutfitEditorScreenState extends State<OutfitEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _fields = <String, TextEditingController>{};
  final _photos = <_Photo>[];
  static const _measurements = {
    'bust': 'Chest / bust',
    'waist': 'Waist',
    'hips': 'Hips',
    'shoulderWidth': 'Shoulder width',
    'sleeveLength': 'Sleeve length',
    'outfitLength': 'Outfit length',
  };
  late final InventoryProvider _inventory;
  late final String _id;
  late String _category, _size, _condition;
  late MeasurementUnit _unit;
  bool _busy = false;
  final _occasions = <String>{};

  @override
  void initState() {
    super.initState();
    _inventory = context.read<InventoryProvider>();
    final o = widget.outfit;
    final l = widget.lender;
    _id = o?.id ?? _inventory.repository.newId();
    _category = o?.category ?? AppConstants.browseCategories.first;
    _size = o?.standardSize ?? AppConstants.standardClothingSizes[2];
    _condition = o?.condition ?? 'Gently Worn';
    _unit = MeasurementUnit.fromString(
      o?.measurements['unit']?.toString() ?? 'cm',
    );
    _occasions.addAll(o?.occasions ?? []);
    final values = {
      'title': o?.title,
      'description': o?.description,
      'colors': o?.colors.join(', '),
      'fabric': o?.fabric,
      'embellishment': o?.embellishment,
      'style': o?.styleTags.join(', '),
      'accessories': o?.includedAccessories.join(', '),
      'stretch': o?.fabricStretch,
      'fit': o?.fitDescription,
      'price': o?.rentalPricePkr,
      'deposit': o?.securityDepositPkr ?? 0,
      'duration': o?.rentalDurationDays ?? 3,
      'extra': o?.additionalDailyRatePkr,
      'late': o?.dailyLateFeePkr ?? 0,
      'pickup': o?.pickupSummary ?? l.collectionHours,
      'cleaning': o?.cleaningRequirements,
      'buffer': o?.cleaningBufferDays ?? l.cleaningPrepDays,
      'alterations': o?.alterationPolicy ?? l.alterationPolicy,
      'damage': o?.damagePolicy ?? l.damagePolicy,
      'missing': o?.missingAccessoryPolicy ?? l.missingAccessoryPolicy,
      for (final key in _measurements.keys) key: o?.measurements[key],
    };
    for (final entry in values.entries) {
      _fields[entry.key] = TextEditingController(
        text: entry.value?.toString() ?? '',
      );
    }
    if (o != null) {
      for (final url in {
        if (o.primaryImageUrl != null) o.primaryImageUrl!,
        ...o.imageUrls,
      }) {
        _photos.add(_Photo(url, url: url));
      }
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
      _recoverPhotos();
  }

  Future<void> _recoverPhotos() async {
    try {
      final response = await _picker.retrieveLostData();
      if (mounted && response.files != null) await _addPhotos(response.files!);
    } catch (error) {
      debugPrint('Photo recovery: $error');
    }
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _value(String key) => _fields[key]!.text.trim();
  int? _number(String key) => int.tryParse(_value(key));
  List<String> _list(String key) =>
      _value(key)
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toSet()
          .toList();

  Outfit _outfit(OutfitStatus status) {
    final images = _photos
        .map((photo) => photo.url)
        .whereType<String>()
        .toList();
    return Outfit(
      id: _id,
      lenderId: widget.lender.uid,
      lenderName: widget.lender.storefrontName,
      city: widget.lender.city,
      title: _value('title'),
      description: _value('description'),
      category: _category,
      standardSize: _size,
      condition: _condition,
      occasions: _occasions.toList(),
      colors: _list('colors'),
      styleTags: _list('style'),
      includedAccessories: _list('accessories'),
      fabric: _value('fabric'),
      embellishment: _value('embellishment'),
      fabricStretch: _value('stretch'),
      fitDescription: _value('fit'),
      measurements: {
        'unit': _unit.shortLabel,
        for (final key in _measurements.keys)
          if (double.tryParse(_value(key)) case final value?) key: value,
      },
      rentalPricePkr: _number('price') ?? 0,
      securityDepositPkr: _number('deposit') ?? 0,
      rentalDurationDays: _number('duration'),
      additionalDailyRatePkr: _number('extra'),
      dailyLateFeePkr: _number('late'),
      cleaningBufferDays: _number('buffer'),
      pickupSummary: _value('pickup'),
      cleaningRequirements: _value('cleaning'),
      alterationPolicy: _value('alterations'),
      damagePolicy: _value('damage'),
      missingAccessoryPolicy: _value('missing'),
      imageUrls: images,
      coverImageUrl: images.isEmpty ? null : images.first,
      status: status,
      createdAt: widget.outfit?.createdAt,
    );
  }

  Future<void> _pick({required bool camera}) async {
    setState(() => _busy = true);
    try {
      if (camera) {
        final photo = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1800,
          maxHeight: 1800,
          imageQuality: 82,
        );
        if (photo != null) await _addPhotos([photo]);
      } else {
        final photos = await _picker.pickMultiImage(
          maxWidth: 1800,
          maxHeight: 1800,
          imageQuality: 82,
        );
        await _addPhotos(photos);
      }
    } catch (error) {
      debugPrint('Photo selection: $error');
      if (mounted) showMessage(context, 'Could not open the photo picker.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _addPhotos(List<XFile> files) async {
    var skipped = false;
    for (final file in files) {
      if (!mounted) return;
      if (_photos.length >= 6 || await file.length() > 8 * 1024 * 1024) {
        skipped = true;
        continue;
      }
      final bytes = await file.readAsBytes();
      final mime = photoContentType(bytes);
      if (mime == null) {
        skipped = true;
        continue;
      }
      if (!mounted) return;
      setState(
        () => _photos.add(
          _Photo(
            _inventory.repository.newId(),
            bytes: bytes,
            contentType: mime,
          ),
        ),
      );
    }
    if (skipped && mounted)
      showMessage(
        context,
        'Choose up to six JPEG, PNG or WebP photographs under 8 MB each.',
      );
  }

  Future<void> _upload() async {
    setState(() => _busy = true);
    for (final photo in _photos.where((p) => p.url == null)) {
      if (!mounted) return;
      setState(() {
        photo.failed = false;
        photo.progress = 0;
      });
      try {
        final url = await _inventory.images.uploadOutfitPhoto(
          outfitId: _id,
          photoId: photo.id,
          bytes: photo.bytes!,
          contentType: photo.contentType!,
          onProgress: (value) {
            if (mounted) setState(() => photo.progress = value);
          },
        );
        photo.url = url.toString();
      } catch (error) {
        debugPrint('Outfit photo upload: $error');
        photo.failed = true;
      }
      photo.progress = null;
    }
    if (mounted) setState(() => _busy = false);
  }

  bool _commissionAccepted = false;

  Future<void> _save(OutfitStatus status) async {
    FocusScope.of(context).unfocus();
    if (!_form.currentState!.validate()) {
      showMessage(context, 'Check the highlighted fields.');
      return;
    }
    final outfit = _outfit(status);
    try {
      if (status == OutfitStatus.published) {
        if (!_commissionAccepted) throw StateError('Acknowledge the commission policy before publishing.');
        if (_photos.any((p) => p.url == null))
          throw StateError('Upload all selected photographs first.');
        InventoryRepository.validatePublication(outfit);
        if (widget.outfit?.isPublished != true &&
            !await confirmAction(
              context,
              'Publish outfit?',
              'Your listing will be visible in the marketplace.',
            ))
          return;
      }
      if (_photos.any((p) => p.url == null) &&
          status != OutfitStatus.published) {
        if (!mounted ||
            !await confirmAction(
              context,
              'Save draft?',
              'Only uploaded photographs will be saved.',
            ))
          return;
      }
      if (!mounted) return;
      setState(() => _busy = true);
      await _inventory.repository.save(outfit, previous: widget.outfit, commissionAccepted: _commissionAccepted);
      if (!mounted) return;
      showMessage(
        context,
        outfit.isPublished ? 'Listing published.' : 'Listing saved.',
      );
      Navigator.pop(context);
    } catch (error) {
      debugPrint('Saving outfit: $error');
      if (mounted)
        showMessage(
          context,
          actionError(error, 'Could not save your listing. Try again.'),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String key,
    String label, {
    int? max,
    int min = 0,
    bool decimal = false,
    int lines = 1,
    String? help,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: _fields[key],
      maxLines: lines,
      maxLength: max == null && !decimal ? 1000 : null,
      keyboardType: max != null || decimal
          ? TextInputType.numberWithOptions(decimal: decimal)
          : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        counterText: '',
      ),
      validator: (text) {
        if (text == null || text.trim().isEmpty) return null;
        if (decimal) {
          final n = double.tryParse(text.trim());
          if (n == null || !n.isFinite || n <= 0 || n > 500)
            return 'Enter a measurement between 0 and 500.';
        } else if (max != null) {
          final n = int.tryParse(text.trim());
          if (n == null || n < min || n > max)
            return 'Enter a whole number from $min to $max.';
        }
        return null;
      },
    ),
  );

  Widget _select(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> change,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: {
        value,
        ...options,
      }.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: (v) {
        if (v != null) setState(() => change(v));
      },
    ),
  );

  Widget _section(String name, List<Widget> fields) => ExpansionTile(
    title: Text(name, style: MehruTypography.titleMedium()),
    initiallyExpanded: name == 'Outfit information',
    maintainState: true,
    childrenPadding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
    children: fields,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.outfit == null ? 'Add outfit' : 'Edit outfit'),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Form(
          key: _form,
          child: AbsorbPointer(
            absorbing: _busy,
            child: ListView(
              padding: const EdgeInsets.all(16),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                _section('Outfit information', [
                  _field('title', 'Outfit title'),
                  _field('description', 'Description', lines: 3),
                  _select(
                    'Category',
                    _category,
                    AppConstants.browseCategories,
                    (v) => _category = v,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 8,
                      children: {...AppConstants.browseOccasions, ..._occasions}
                          .map(
                            (v) => FilterChip(
                              label: Text(v),
                              selected: _occasions.contains(v),
                              onSelected: (selected) => setState(() {
                                if (selected) {
                                  _occasions.add(v);
                                } else {
                                  _occasions.remove(v);
                                }
                              }),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  _field('colors', 'Colours', help: 'Separate with commas'),
                  _field('fabric', 'Fabric'),
                  _field('embellishment', 'Embellishment'),
                  _field('style', 'Style tags', help: 'Separate with commas'),
                  _select(
                    'Condition',
                    _condition,
                    AppConstants.outfitConditions,
                    (v) => _condition = v,
                  ),
                  _field(
                    'accessories',
                    'Included accessories',
                    help: 'Separate with commas',
                  ),
                ]),
                _section('Size and fit', [
                  _select(
                    'Standard size',
                    _size,
                    AppConstants.standardClothingSizes,
                    (v) => _size = v,
                  ),
                  _select(
                    'Measurement unit',
                    _unit.displayName,
                    MeasurementUnit.values.map((v) => v.displayName).toList(),
                    (v) {
                      final target = MeasurementUnit.values.firstWhere(
                        (m) => m.displayName == v,
                      );
                      for (final key in _measurements.keys) {
                        final value = UserMeasurements.convertValue(
                          double.tryParse(_value(key)),
                          from: _unit,
                          to: target,
                        );
                        if (value != null)
                          _fields[key]!.text = value.toString();
                      }
                      _unit = target;
                    },
                  ),
                  for (final entry in _measurements.entries)
                    _field(entry.key, entry.value, decimal: true),
                  _field('stretch', 'Fabric stretch'),
                  _field('fit', 'Fit description'),
                  _field(
                    'alterations',
                    'Temporary alteration policy',
                    lines: 2,
                  ),
                ]),
                _section('Pricing and policies', [
                  _field('price', 'Rental price (PKR)', max: 10000000, min: 1),
                  _field(
                    'deposit',
                    'Refundable security deposit (PKR)',
                    max: 10000000,
                  ),
                  ListenableBuilder(
                    listenable: Listenable.merge([_fields['price']!, _fields['deposit']!]),
                    builder: (context, _) {
                      final rental = _number('price') ?? 0;
                      final commission = rentalCommission(rental);
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text([
                          'Rental price · ${pkr(rental)}',
                          'Mehru commission (15%) · ${pkr(commission)}',
                          'Net lender earnings (85%) · ${pkr(rental - commission)}',
                          'Refundable deposit · ${pkr(_number('deposit') ?? 0)}',
                        ].join('\n')),
                      );
                    },
                  ),
                  const Text(commissionPolicy),
                  CheckboxListTile(
                    title: const Text('I acknowledge the commission policy.'),
                    value: _commissionAccepted,
                    onChanged: _busy ? null : (value) => setState(() => _commissionAccepted = value == true),
                  ),
                  _field(
                    'duration',
                    'Included rental days',
                    max: RentalDate.maxReservedDays,
                    min: 1,
                  ),
                  _field(
                    'extra',
                    'Additional daily rental rate (PKR)',
                    max: 10000000,
                  ),
                  _field(
                    'late',
                    'Daily late return charge (PKR)',
                    max: 10000000,
                  ),
                  _field(
                    'pickup',
                    'Public collection and return guidance',
                    lines: 2,
                    help: 'Keep exact addresses in your private profile.',
                  ),
                  _field('cleaning', 'Cleaning requirements', lines: 2),
                  _field('buffer', 'Cleaning buffer (days)', max: 7),
                  _field('damage', 'Damage policy', lines: 2),
                  _field('missing', 'Missing accessory policy', lines: 2),
                ]),
                _section('Outfit photographs', [
                  if (!_inventory.images.isConfigured)
                    const Text(
                      'Upload hosting is unavailable. You can save a draft.',
                    ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _photos.length >= 6
                            ? null
                            : () => _pick(camera: false),
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(kIsWeb ? 'Choose files' : 'Gallery'),
                      ),
                      if (!kIsWeb &&
                          defaultTargetPlatform == TargetPlatform.android)
                        OutlinedButton.icon(
                          onPressed: _photos.length >= 6
                              ? null
                              : () => _pick(camera: true),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Camera'),
                        ),
                    ],
                  ),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: _photos.length,
                    onReorder: (old, next) => setState(
                      () => _photos.insert(
                        next > old ? next - 1 : next,
                        _photos.removeAt(old),
                      ),
                    ),
                    itemBuilder: (context, index) {
                      final photo = _photos[index];
                      return ListTile(
                        key: ValueKey(photo.id),
                        leading: photo.bytes == null
                            ? OutfitThumbnail(photo.url)
                            : Image.memory(
                                photo.bytes!,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const Icon(Icons.broken_image_outlined),
                              ),
                        title: Text(
                          index == 0
                              ? 'Cover photograph'
                              : 'Photograph ${index + 1}',
                        ),
                        subtitle: photo.progress != null
                            ? LinearProgressIndicator(value: photo.progress)
                            : Text(
                                photo.failed
                                    ? 'Upload failed'
                                    : photo.url == null
                                    ? 'Ready to upload'
                                    : 'Uploaded',
                              ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (index != 0)
                              IconButton(
                                tooltip: 'Set as cover',
                                onPressed: () => setState(
                                  () => _photos.insert(
                                    0,
                                    _photos.removeAt(index),
                                  ),
                                ),
                                icon: const Icon(Icons.star_border),
                              ),
                            IconButton(
                              tooltip: 'Remove',
                              onPressed: () =>
                                  setState(() => _photos.removeAt(index)),
                              icon: const Icon(Icons.close),
                            ),
                            ReorderableDragStartListener(
                              index: index,
                              child: const Icon(Icons.drag_handle),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (_photos.any((p) => p.url == null))
                    TextButton(
                      onPressed: _inventory.images.isConfigured
                          ? _upload
                          : null,
                      child: Text(
                        _photos.any((p) => p.failed)
                            ? 'Retry uploads'
                            : 'Upload photographs',
                      ),
                    ),
                ]),
                const SizedBox(height: 14),
                MehruButton(
                  label: 'Preview outfit',
                  variant: MehruButtonVariant.secondary,
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => OutfitPreviewScreen(
                          outfitId: _id,
                          initialOutfit: _outfit(OutfitStatus.draft),
                          lenderPreview: true,
                          previewPhotos: _photos
                              .map((p) => p.bytes ?? p.url!)
                              .toList(),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                if (widget.outfit?.isPublished != true)
                  MehruButton(
                    label: widget.outfit?.status == OutfitStatus.hidden
                        ? 'Save changes'
                        : 'Save draft',
                    variant: MehruButtonVariant.secondary,
                    onPressed: () =>
                        _save(widget.outfit?.status ?? OutfitStatus.draft),
                  ),
                const SizedBox(height: 10),
                MehruButton(
                  label: widget.outfit?.isPublished == true
                      ? 'Save listing'
                      : 'Publish outfit',
                  isLoading: _busy,
                  onPressed: () => _save(OutfitStatus.published),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
