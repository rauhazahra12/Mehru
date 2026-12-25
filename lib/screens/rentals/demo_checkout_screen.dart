import 'package:flutter/material.dart';

import '../../models/outfit.dart';
import 'payment_screens.dart';

class DemoCheckoutScreen extends StatelessWidget {
  const DemoCheckoutScreen({super.key, required this.outfit});

  final Outfit outfit;

  @override
  Widget build(BuildContext context) => demoPaymentForm(outfit);
}
