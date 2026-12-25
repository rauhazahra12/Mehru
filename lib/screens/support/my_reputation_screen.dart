import 'package:flutter/material.dart';

import '../../models/rental_booking.dart';
import '../../repositories/rental_repository.dart';
import 'review_section.dart';

class MyReputationScreen extends StatelessWidget {
  const MyReputationScreen({
    super.key,
    required this.uid,
    required this.lender,
  });
  final String uid;
  final bool lender;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reviews and reputation')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        StreamBuilder<List<RentalBooking>>(
          stream: RentalRepository().watchBookings(uid, lender: lender),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Rental history is unavailable.');
            }
            if (!snapshot.hasData) return const LinearProgressIndicator();
            return RentalReputationFacts(bookings: snapshot.data!);
          },
        ),
        ReputationSection(id: uid, customer: !lender),
      ],
    ),
  );
}
