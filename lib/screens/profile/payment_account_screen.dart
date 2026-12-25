import 'package:flutter/material.dart';

import '../../core/utils/validators.dart';
import '../../repositories/user_repository.dart';
import '../../widgets/mehru_button.dart';
import '../../widgets/mehru_text_field.dart';
import '../../widgets/rental_ui.dart';

class PaymentAccountScreen extends StatefulWidget {
  const PaymentAccountScreen({super.key, required this.uid});

  final String uid;

  @override
  State<PaymentAccountScreen> createState() => _PaymentAccountScreenState();
}

class _PaymentAccountScreenState extends State<PaymentAccountScreen> {
  final _repository = UserRepository();
  final _form = GlobalKey<FormState>();
  final _platform = TextEditingController();
  final _number = TextEditingController();
  late Future<void> _loading = _load();
  bool _saving = false;

  Future<void> _load() async {
    final account = await _repository.fetchPaymentAccount(widget.uid);
    if (!mounted) return;
    _platform.text = account?['platform'] ?? '';
    _number.text = account?['number'] ?? '';
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await _repository.savePaymentAccount(
        widget.uid,
        _platform.text.trim(),
        Validators.normalizePakistaniPhone(_number.text),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) showMessage(context, 'Could not save your payment account.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    _platform.dispose();
    _number.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Private payment account')),
    body: FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: LoadFailure(
              'Could not load your payment account.',
              () => setState(() => _loading = _load()),
            ),
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                'Only you can see the full number in Profile. Use this account for payments through Mehru checkout.',
              ),
              const SizedBox(height: 16),
              MehruTextField(
                label: 'Payment platform',
                controller: _platform,
                validator: Validators.validatePaymentPlatform,
                enabled: !_saving,
              ),
              const SizedBox(height: 12),
              MehruTextField(
                label: 'Account mobile number',
                controller: _number,
                keyboardType: TextInputType.phone,
                validator: Validators.validatePakistaniPhone,
                enabled: !_saving,
              ),
              const SizedBox(height: 16),
              MehruButton(
                label: 'Save payment account',
                onPressed: _save,
                isLoading: _saving,
              ),
            ],
          ),
        );
      },
    ),
  );
}
