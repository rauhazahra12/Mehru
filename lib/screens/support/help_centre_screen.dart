import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

import '../../models/rental_booking.dart';
import '../../models/rental_payment.dart';
import '../../repositories/safety_repository.dart';
import '../../services/manual_email_service.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';
import '../rentals/payment_screens.dart'
    show pickPrivatePhoto, showPrivateRentalImage;

void openSafetyPage(BuildContext context, Widget page) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));
}

class HelpCentreScreen extends StatelessWidget {
  const HelpCentreScreen({super.key});

  static const _faq = {
    'How does Mehru work?': 'Browse Pakistani occasionwear, agree on your dates and terms in chat, and collect and return the outfit in person.',
    'How do I manage my listings?': 'Register as a lender, then use Studio or Listings. Use actual photographs, accurate measurements and up-to-date availability.',
    'How do I negotiate a rental and use Deal Done?': 'Discuss dates, price and handover in Mehru chat. The customer presses Deal Done to request the agreed rental. The lender confirms the details or requests changes before the customer can pay.',
    'Where do I pay and submit payment proof?': 'Open checkout in Rental Details after lender confirmation. Pay through Easypaisa or JazzCash and submit the platform and number you paid from with your confirmation screenshot.',
    'How are commission and payouts calculated?': 'Mehru deducts 15% from the rental price. Mehru transfers the remaining rental earnings after payment verification and both collection checklists.',
    'How are cancellations and refunds handled?': 'Either party can cancel before collection under the agreed terms. Mehru reviews recorded payments. Open a dispute from Rental Details if you disagree with a charge or refund.',
    'What happens at collection and return?': 'Meet at the agreed location and time, check the garment and included accessories, and complete the handover checklists. Use private condition evidence if available.',
    'What if an outfit is damaged or returned late?': 'Use the agreed rental policies and evidence to propose itemized charges. The customer can accept or dispute them. Mehru reviews disputed charges and records the settlement.',
    'How do reviews, reports and blocking work?': 'Both parties can review a completed rental once. Report safety concerns from listings, storefronts or chat. Blocking stops new messages and rental requests while preserving existing rentals and conversation history.',
    'What can Gul and Mehr do?': 'Gul helps customers find outfits and understand rentals. Mehr helps lenders prepare listings and understand inventory and rentals. Review AI suggestions before acting. Keep payment screenshots, wallet numbers and transfer references out of AI chat.',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Help Centre')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const MehruCard(child: Text(demoPaymentNotice)),
        for (final entry in _faq.entries)
          ExpansionTile(
            title: Text(entry.key),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(entry.value),
              ),
            ],
          ),
        ListTile(
          leading: const Icon(Icons.mail_outline),
          title: const Text('Contact Mehru Support'),
          onTap: () => openSafetyPage(context, const ContactSupportScreen()),
        ),
        ListTile(
          leading: const Icon(Icons.flag_outlined),
          title: const Text('My reports and disputes'),
          onTap: () => openSafetyPage(context, const SafetyCasesScreen()),
        ),
      ],
    ),
  );
}

class ContactSupportScreen extends StatefulWidget {
  const ContactSupportScreen({super.key, this.bookingId, this.payout = false});
  final String? bookingId;
  final bool payout;

  @override
  State<ContactSupportScreen> createState() => _ContactSupportScreenState();
}

class _ContactSupportScreenState extends State<ContactSupportScreen> {
  final _form = GlobalKey<FormState>();
  late final _subject = TextEditingController(
    text: widget.payout ? 'Help with a lender payout' : null,
  );
  late final _message = TextEditingController(
    text: widget.payout
        ? 'Please review the payout status for this booking. My concern is: '
        : null,
  );
  late final _reference = TextEditingController(text: widget.bookingId);

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Contact Mehru Support')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            AppConstants.supportEmail.isEmpty
                ? 'The official support email has not been configured.'
                : AppConstants.supportEmail,
          ),
          const Text(
            'The email opens as a draft. Send it from your email app.',
          ),
          TextFormField(
            controller: _reference,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Booking reference (optional)',
            ),
          ),
          TextFormField(
            controller: _subject,
            maxLength: 100,
            decoration: const InputDecoration(labelText: 'Subject'),
            validator: (text) =>
                text!.trim().isEmpty ? 'Enter a subject.' : null,
          ),
          TextFormField(
            controller: _message,
            maxLength: 2000,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Message'),
            validator: (text) =>
                text!.trim().isEmpty ? 'Enter a message.' : null,
          ),
          FilledButton(
            onPressed: AppConstants.supportEmail.isEmpty
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    final opened = await composeMehruEmail(
                      recipient: AppConstants.supportEmail,
                      subject: _subject.text.trim(),
                      body: [
                        if (_reference.text.trim().isNotEmpty)
                          'Booking: ${_reference.text.trim()}',
                        _message.text.trim(),
                      ].join('\n\n'),
                    );
                    if (context.mounted) {
                      showMessage(
                        context,
                        opened
                            ? 'Email draft opened. Send it from your email app.'
                            : 'Draft copied. Paste it into your email app and send it.',
                      );
                    }
                  },
            child: const Text('Open email draft'),
          ),
        ],
      ),
    ),
  );
}

class SafetyCaseForm extends StatefulWidget {
  const SafetyCaseForm({
    super.key,
    required this.kind,
    required this.reference,
    this.booking,
    this.messageId,
    this.relatedRecord,
  });
  final String kind, reference;
  final String? messageId, relatedRecord;
  final RentalBooking? booking;

  @override
  State<SafetyCaseForm> createState() => _SafetyCaseFormState();
}

class _SafetyCaseFormState extends State<SafetyCaseForm> {
  static const _reports = [
    'Suspicious payment request',
    'Misleading listing',
    'Harassment',
    'Rental safety',
    'Other',
  ];
  static const _disputes = [
    'Incorrect deal details',
    'Customer payment verification',
    'Lender payout issue',
    'Deposit refund',
    'Outfit condition',
    'Additional charges',
    'Cancellation',
    'Late return',
    'Other rental concerns',
  ];

  final _repo = SafetyRepository();
  final _form = GlobalKey<FormState>();
  final _description = TextEditingController();
  String? _category;
  Uint8List? _photo;
  bool _busy = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    try {
      final photo = await pickPrivatePhoto();
      if (mounted && photo != null) setState(() => _photo = photo);
    } catch (e) {
      if (mounted) {
        showMessage(context, actionError(e, 'Could not select evidence.'));
      }
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final dispute = widget.booking != null;
    DocumentReference<SafetyData>? record;
    try {
      record = await _repo.submitCase(
        category: _category!,
        description: _description.text,
        kind: widget.kind,
        reference: widget.reference,
        messageId: widget.messageId,
        dispute: dispute,
        relatedRecord: widget.relatedRecord,
      );
      final photo = _photo;
      if (photo != null) await _repo.attachCaseEvidence(record, photo);
      if (!mounted) return;
      showMessage(
        context,
        dispute
            ? 'Dispute submitted for review.'
            : 'Report submitted for review.',
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      if (record != null) {
        showMessage(
          context,
          'Case submitted. The evidence upload could not be completed.',
        );
        Navigator.pop(context);
      } else {
        showMessage(
          context,
          'Could not submit this case. Verify your email and check the reference.',
        );
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dispute = widget.booking != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(dispute ? 'Raise a rental dispute' : 'Submit a report'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Reference: ${widget.reference}'),
            if (widget.relatedRecord != null)
              Text('Related record: ${widget.relatedRecord}'),
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final label in dispute ? _disputes : _reports)
                  DropdownMenuItem(value: label, child: Text(label)),
              ],
              onChanged: _busy
                  ? null
                  : (value) => setState(() => _category = value),
              validator: (value) => value == null ? 'Choose a category.' : null,
            ),
            TextFormField(
              controller: _description,
              maxLines: 6,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Describe what happened',
              ),
              validator: (value) =>
                  value!.trim().isEmpty ? 'Describe the issue.' : null,
            ),
            if (_repo.evidence.scopedConfigured)
              TextButton.icon(
                onPressed: _busy ? null : _pick,
                icon: const Icon(Icons.attachment),
                label: Text(
                  _photo == null
                      ? 'Attach private evidence'
                      : 'Replace attached evidence',
                ),
              )
            else
              const Text(
                'Private evidence uploads are unavailable. The written case can still be submitted.',
              ),
            if (_photo != null)
              TextButton(
                onPressed: _busy ? null : () => setState(() => _photo = null),
                child: const Text('Remove attachment'),
              ),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy ? 'Submitting…' : 'Submit for review'),
            ),
          ],
        ),
      ),
    );
  }
}

class SafetyCasesScreen extends StatelessWidget {
  const SafetyCasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = SafetyRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('My reports and disputes')),
      body: !repo.canAccess
          ? const Center(
              child: Text(
                'Verify your email to view your reports and disputes.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                for (final dispute in [false, true]) ...[
                  Text(
                    dispute ? 'Disputes' : 'Reports',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  StreamBuilder<QuerySnapshot<SafetyData>>(
                    stream: repo.cases(dispute),
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return const Text('Cases could not be loaded.');
                      }
                      if (!snapshot.hasData) {
                        return const LinearProgressIndicator();
                      }
                      final docs = [...snapshot.data!.docs]
                        ..sort((a, b) {
                          final first = a.data()['createdAt'] as Timestamp?;
                          final second = b.data()['createdAt'] as Timestamp?;
                          return (second ?? Timestamp(0, 0)).compareTo(
                            first ?? Timestamp(0, 0),
                          );
                        });
                      if (docs.isEmpty) {
                        return const Text('No cases submitted.');
                      }
                      return Column(
                        children: [
                          for (final doc in docs)
                            ExpansionTile(
                              title: Text(doc['category'] as String),
                              subtitle: Text(doc['status'] as String),
                              children: [
                                ListTile(
                                  title: Text(doc['description'] as String),
                                  subtitle: Text(
                                    [
                                      'Reference: ${doc['reference']}',
                                      if (doc.data()['resolution']
                                          case final String resolution)
                                        resolution,
                                    ].join('\n'),
                                  ),
                                ),
                                if (repo.evidence.scopedConfigured)
                                  _CaseEvidenceAction(
                                    key: ValueKey(doc.reference.path),
                                    record: doc,
                                  ),
                              ],
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ],
            ),
    );
  }
}

class _CaseEvidenceAction extends StatefulWidget {
  const _CaseEvidenceAction({super.key, required this.record});
  final QueryDocumentSnapshot<SafetyData> record;

  @override
  State<_CaseEvidenceAction> createState() => _CaseEvidenceActionState();
}

class _CaseEvidenceActionState extends State<_CaseEvidenceAction> {
  final _repo = SafetyRepository();
  bool _busy = false;

  Future<void> _attach() async {
    setState(() => _busy = true);
    try {
      final photo = await pickPrivatePhoto();
      if (photo == null || !mounted) return;
      await _repo.attachCaseEvidence(widget.record.reference, photo);
      if (mounted) showMessage(context, 'Private evidence attached.');
    } catch (_) {
      if (mounted) showMessage(context, 'Could not attach private evidence.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    if (record.data()['evidence'] case final String id) {
      return TextButton.icon(
        onPressed: () => showPrivateRentalImage(
          context,
          _repo.evidence.readScoped(
            record.reference.parent.id,
            record.id,
            record.id,
            id,
          ),
        ),
        icon: const Icon(Icons.image_outlined),
        label: const Text('View private evidence'),
      );
    }
    if (record['status'] != 'Submitted') return const SizedBox.shrink();
    return TextButton.icon(
      onPressed: _busy ? null : _attach,
      icon: const Icon(Icons.attachment),
      label: const Text('Attach private evidence'),
    );
  }
}

class BlockAccountTile extends StatelessWidget {
  const BlockAccountTile({super.key, required this.id, required this.name});
  final String id, name;

  @override
  Widget build(BuildContext context) {
    final repo = SafetyRepository();
    return StreamBuilder<bool>(
      stream: repo.watchOwnBlock(id),
      builder: (context, snapshot) => ListTile(
        leading: const Icon(Icons.block_outlined),
        title: Text(
          snapshot.data == true ? 'Unblock account' : 'Block account',
        ),
        onTap: !snapshot.hasData
            ? null
            : () async {
                try {
                  await repo.setBlocked(id, !snapshot.data!, label: name);
                } catch (_) {
                  if (context.mounted) {
                    showMessage(context, 'Could not update this block.');
                  }
                }
              },
      ),
    );
  }
}

class BlockedAccountsScreen extends StatelessWidget {
  const BlockedAccountsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = SafetyRepository();
    return Scaffold(
      appBar: AppBar(title: const Text('Blocked accounts')),
      body: !repo.canAccess
          ? const Center(
              child: Text('Verify your email to manage blocked accounts.'),
            )
          : StreamBuilder<QuerySnapshot<SafetyData>>(
              stream: repo.blocked(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load blocked accounts.'),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final records = snapshot.data!.docs;
                if (records.isEmpty) {
                  return const Center(child: Text('No blocked accounts.'));
                }
                return ListView(
                  children: [
                    for (final record in records)
                      ListTile(
                        title: Text(record['label'] as String),
                        trailing: TextButton(
                          onPressed: () async {
                            try {
                              await repo.setBlocked(record.id, false);
                            } catch (_) {
                              if (context.mounted) {
                                showMessage(
                                  context,
                                  'Could not unblock this account.',
                                );
                              }
                            }
                          },
                          child: const Text('Unblock'),
                        ),
                      ),
                  ],
                );
              },
            ),
    );
  }
}

class RentalSafetyScreen extends StatelessWidget {
  const RentalSafetyScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Rental safety')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        MehruCard(
          child: Text(
            'Confirm the deal before paying. Use Mehru checkout to pay the rental price by Easypaisa or JazzCash. Upload the confirmation screenshot in checkout and keep account details out of chat.\n\n'
            'Keep arrangements in Mehru chat, inspect and photograph the outfit through the private handover tools when available, and record collection and return. Report suspicious requests or raise a booking dispute through the app.\n\n'
            'Email verification confirms access to an inbox. Treat AI suggestions as drafts and keep identity documents, wallet details and payment proofs out of assistant chats.',
          ),
        ),
      ],
    ),
  );
}
