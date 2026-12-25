import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/rental_booking.dart';
import '../../repositories/safety_repository.dart';
import '../../widgets/mehru_card.dart';
import '../../widgets/rental_ui.dart';

const _criteria = {
  'overall': 'Overall rental experience',
  'communication': 'Communication',
  'quality': 'Outfit quality',
  'accuracy': 'Description and measurement accuracy',
  'cleanliness': 'Cleanliness',
  'punctuality': 'Punctuality',
  'handling': 'Outfit handling',
};

String _ratingLabel(SafetyData review, {String criterion = 'overall'}) =>
    '${(review['ratings'] as Map)[criterion]} / 5 · Verified rental';

class ReviewSection extends StatefulWidget {
  const ReviewSection({super.key, required this.booking, required this.lender});
  final RentalBooking booking;
  final bool lender;

  @override
  State<ReviewSection> createState() => _ReviewSectionState();
}

class _ReviewSectionState extends State<ReviewSection> {
  final _repo = SafetyRepository();
  late final _mine = _repo.bookingReview(widget.booking.id, widget.lender);
  late final _other = _repo.bookingReview(widget.booking.id, !widget.lender);

  @override
  Widget build(BuildContext context) => MehruCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Verified rental reviews',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        StreamBuilder<DocumentSnapshot<SafetyData>>(
          stream: _mine,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Your review could not be loaded.');
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            final review = snapshot.data!.data();
            if (review != null) {
              return ListTile(
                title: Text('Your review · ${_ratingLabel(review)}'),
                subtitle: Text(review['feedback'] as String),
              );
            }
            return FilledButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => _ReviewForm(
                    booking: widget.booking,
                    lender: widget.lender,
                  ),
                ),
              ),
              child: const Text('Write a review'),
            );
          },
        ),
        StreamBuilder<DocumentSnapshot<SafetyData>>(
          stream: _other,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('The other review could not be loaded.');
            }
            final review = snapshot.data?.data();
            return review == null
                ? const SizedBox.shrink()
                : ListTile(
                    title: Text(_ratingLabel(review)),
                    subtitle: Text(review['feedback'] as String),
                  );
          },
        ),
      ],
    ),
  );
}

class _ReviewForm extends StatefulWidget {
  const _ReviewForm({required this.booking, required this.lender});
  final RentalBooking booking;
  final bool lender;

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  final _feedback = TextEditingController();
  final _ratings = <String, int>{};
  bool _busy = false;

  @override
  void dispose() {
    _feedback.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await SafetyRepository().review(widget.booking, _ratings, _feedback.text);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      showMessage(
        context,
        'Could not submit the review. A completed rental accepts one review per participant.',
      );
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keys = [
      'overall',
      'communication',
      if (widget.lender) ...[
        'punctuality',
        'handling',
      ] else ...[
        'quality',
        'accuracy',
        'cleanliness',
      ],
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Review your rental')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              widget.booking.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              widget.lender
                  ? 'Your feedback can be read by the rental participants.'
                  : 'Your feedback appears with the outfit and storefront. Keep contact details out of your review.',
            ),
            for (final key in keys) ...[
              const SizedBox(height: 12),
              Text(_criteria[key]!),
              Wrap(
                children: [
                  for (var value = 1; value <= 5; value++)
                    IconButton(
                      tooltip: '$value stars for ${_criteria[key]}',
                      onPressed: _busy
                          ? null
                          : () => setState(() => _ratings[key] = value),
                      icon: Icon(
                        (_ratings[key] ?? 0) >= value
                            ? Icons.star
                            : Icons.star_border,
                      ),
                    ),
                ],
              ),
            ],
            TextField(
              controller: _feedback,
              maxLength: 1200,
              maxLines: 4,
              enabled: !_busy,
              decoration: const InputDecoration(
                labelText: 'Written feedback (optional)',
              ),
            ),
            FilledButton(
              onPressed: _busy || _ratings.length != keys.length ? null : _save,
              child: Text(_busy ? 'Submitting…' : 'Submit review'),
            ),
          ],
        ),
      ),
    );
  }
}

class ReputationSection extends StatefulWidget {
  const ReputationSection({
    super.key,
    required this.id,
    this.outfit = false,
    this.customer = false,
  });
  final String id;
  final bool outfit, customer;

  @override
  State<ReputationSection> createState() => _ReputationSectionState();
}

class _ReputationSectionState extends State<ReputationSection> {
  final _repo = SafetyRepository();
  late final _reviews = widget.customer
      ? _repo.customerReputation()
      : _repo.reputation(widget.id, outfit: widget.outfit);

  @override
  Widget build(
    BuildContext context,
  ) => StreamBuilder<QuerySnapshot<SafetyData>>(
    stream: _reviews,
    builder: (context, snapshot) {
      if (snapshot.hasError) return const Text('Reviews are unavailable.');
      if (!snapshot.hasData) return const LinearProgressIndicator();
      final reviews = snapshot.data!.docs.map((doc) => doc.data()).toList()
        ..sort(
          (a, b) => (b['submittedAt'] as Timestamp? ?? Timestamp(0, 0))
              .compareTo(a['submittedAt'] as Timestamp? ?? Timestamp(0, 0)),
        );
      final count = reviews.length;
      final criterion = widget.outfit ? 'quality' : 'overall';
      final average = count == 0
          ? 0.0
          : reviews.fold<int>(
                  0,
                  (su, review) =>
                      su + ((review['ratings'] as Map)[criterion] as int),
                ) /
                count;
      return ExpansionTile(
        tilePadding: EdgeInsets.zero,
        leading: const Icon(Icons.star_outline),
        title: Text(
          count == 0
              ? 'No verified rental reviews yet'
              : '${average.toStringAsFixed(1)} / 5 · $count verified rental ${count == 1 ? 'review' : 'reviews'}',
        ),
        children: [
          for (final review in reviews)
            ListTile(
              title: Text(_ratingLabel(review, criterion: criterion)),
              subtitle: Text(review['feedback'] as String),
            ),
        ],
      );
    },
  );
}

class RentalReputationFacts extends StatelessWidget {
  const RentalReputationFacts({super.key, required this.bookings});
  final List<RentalBooking> bookings;

  @override
  Widget build(BuildContext context) {
    final completed = bookings
        .where((b) => b.status == RentalStatus.completed)
        .toList();
    final recorded = completed
        .where((b) => b.data['actualReturnAt'] is Timestamp)
        .toList();
    final onTime = recorded
        .where(
          (b) => !(b.data['actualReturnAt'] as Timestamp).toDate().isAfter(
            RentalDate.atTime(b.period.end, b.period.returnMinute),
          ),
        )
        .length;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.verified_outlined),
      title: Text(
        completed.isEmpty
            ? 'New to Mehru'
            : '${completed.length} completed rentals',
      ),
      subtitle: recorded.isEmpty
          ? null
          : Text('$onTime of ${recorded.length} recorded returns on time'),
    );
  }
}
