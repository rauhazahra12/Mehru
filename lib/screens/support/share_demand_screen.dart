import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../repositories/safety_repository.dart';
import '../../widgets/rental_ui.dart';

class ShareDemandScreen extends StatefulWidget {
  const ShareDemandScreen({super.key});

  @override
  State<ShareDemandScreen> createState() => _ShareDemandScreenState();
}

class _ShareDemandScreenState extends State<ShareDemandScreen> {
  final _repo = SafetyRepository();
  late final _shared = _repo.ownDemand();
  final _budget = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _city, _occasion, _category, _color;
  DateTime? _date;
  bool _consent = false, _busy = false;

  @override
  void dispose() {
    _budget.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (!_form.currentState!.validate() || !_consent || _date == null) return;
    setState(() => _busy = true);
    try {
      await _repo.shareDemand(
        city: _city!,
        occasion: _occasion!,
        category: _category!,
        color: _color!,
        budget: int.parse(_budget.text.trim()),
        event: _date!,
      );
      if (!mounted) return;
      setState(() => _consent = false);
      showMessage(context, 'Your outfit request was shared.');
    } catch (_) {
      if (mounted) showMessage(context, 'Could not share your request.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _choice(
    String label,
    Iterable<String> values,
    ValueChanged<String?> change,
  ) => DropdownButtonFormField<String>(
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final value in values)
        DropdownMenuItem(value: value, child: Text(value)),
    ],
    onChanged: _busy ? null : change,
    validator: (value) => value == null ? 'Choose a value.' : null,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Share an outfit request')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Share these requirements with registered Mehru lenders. Your name, messages and measurements stay private.',
          ),
          _choice(
            'City',
            AppConstants.pakistaniCities,
            (value) => _city = value,
          ),
          _choice(
            'Occasion',
            AppConstants.browseOccasions,
            (value) => _occasion = value,
          ),
          _choice(
            'Category',
            AppConstants.browseCategories,
            (value) => _category = value,
          ),
          _choice('Colour', [
            'Green',
            'Red',
            'Blue',
            'Pink',
            'Yellow',
            'White',
            ...AppConstants.styleColorSwatches.keys,
          ], (value) => _color = value),
          TextFormField(
            controller: _budget,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Maximum rental price in PKR',
            ),
            validator: (value) {
              final amount = int.tryParse(value!.trim());
              return amount == null || amount < 1 || amount > 10000000
                  ? 'Enter a valid amount.'
                  : null;
            },
          ),
          TextButton.icon(
            onPressed: _busy
                ? null
                : () async {
                    final now = DateUtils.dateOnly(DateTime.now());
                    final selected = await showDatePicker(
                      context: context,
                      firstDate: now,
                      lastDate: now.add(const Duration(days: 89)),
                      initialDate: _date ?? now,
                    );
                    if (mounted && selected != null) {
                      setState(() => _date = selected);
                    }
                  },
            icon: const Icon(Icons.event_outlined),
            label: Text(
              _date == null
                  ? 'Choose event date'
                  : MaterialLocalizations.of(context).formatMediumDate(_date!),
            ),
          ),
          CheckboxListTile(
            title: const Text(
              'I agree to share these outfit requirements with Mehru lenders.',
            ),
            value: _consent,
            onChanged: _busy
                ? null
                : (value) => setState(() => _consent = value!),
          ),
          FilledButton(
            onPressed: _busy || !_consent || _date == null ? null : _share,
            child: const Text('Share request'),
          ),
          const Divider(),
          Text(
            'Your shared requests',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          StreamBuilder<QuerySnapshot<SafetyData>>(
            stream: _shared,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('Could not load shared requests.');
              }
              if (!snapshot.hasData) return const LinearProgressIndicator();
              if (snapshot.data!.docs.isEmpty) {
                return const Text('You have no shared requests.');
              }
              return Column(
                children: [
                  for (final doc in snapshot.data!.docs)
                    ListTile(
                      title: Text(doc['label'] as String),
                      trailing: TextButton(
                        onPressed: () async {
                          try {
                            await _repo.withdrawDemand(doc.id);
                          } catch (_) {
                            if (context.mounted) {
                              showMessage(
                                context,
                                'Could not withdraw the request.',
                              );
                            }
                          }
                        },
                        child: const Text('Withdraw'),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );
}
