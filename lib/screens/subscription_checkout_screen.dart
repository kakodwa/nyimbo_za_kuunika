import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/settings_provider.dart';
import '../services/analytics_service.dart';
import '../utils/app_theme.dart';

class SubscriptionCheckoutScreen extends StatefulWidget {
  const SubscriptionCheckoutScreen({Key? key}) : super(key: key);

  @override
  State<SubscriptionCheckoutScreen> createState() =>
      _SubscriptionCheckoutScreenState();
}

class _SubscriptionCheckoutScreenState
    extends State<SubscriptionCheckoutScreen> {
  String selectedPlan = 'monthly';
  String selectedMethod = 'airtel_money';

  final _formKey = GlobalKey<FormState>();
  final phoneController = TextEditingController();
  final nameController = TextEditingController();

  Timer? _timer;
  bool loading = false;

  bool get isMobile =>
      selectedMethod == 'airtel_money' || selectedMethod == 'tnm_mpamba';

  final paymentMethods = [
    {"value": "airtel_money", "name": "Airtel Money", "icon": Icons.phone_android},
    {"value": "tnm_mpamba", "name": "TNM Mpamba", "icon": Icons.phone_iphone},
    {"value": "visa_card", "name": "Visa / Mastercard", "icon": Icons.credit_card},
  ];

  double get amount => selectedPlan == 'yearly' ? 5000 : 1000;

  @override
  void dispose() {
    phoneController.dispose();
    nameController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _showProcessingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppTheme.zecBlue),
            const SizedBox(height: 16),
            Text(
              isMobile
                  ? "Please enter your PIN on your phone to complete payment"
                  : "Waiting for PayChangu payment confirmation...",
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> initiatePayment() async {
    if (isMobile && !_formKey.currentState!.validate()) return;

    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!settings.isLoggedIn) return;

    setState(() => loading = true);

    try {
      final response = await http
          .post(
            Uri.parse('${AnalyticsService.baseUrl}/api/payments/initiate_payment/'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Token ${settings.authToken}',
            },
            body: jsonEncode({
              'plan': selectedPlan,
              'payment_method': selectedMethod,
              if (isMobile) 'phone_number': phoneController.text.trim(),
              if (isMobile) 'mobile_name': nameController.text.trim(),
            }),
          )
          .timeout(const Duration(seconds: 15));

      final res = jsonDecode(response.body);
      if (response.statusCode != 200) {
        throw Exception(res['error'] ?? 'Could not start payment');
      }

      final String paymentReference = res['payment_reference'];
      final String? checkoutUrl =
          res['checkout_url'] ?? res['paychangu']?['checkout_url'];

      if (checkoutUrl != null && checkoutUrl.isNotEmpty) {
        await launchUrl(
          Uri.parse(checkoutUrl),
          mode: LaunchMode.externalApplication,
        );
      }

      if (!mounted) return;
      _startPolling(paymentReference);
      _showProcessingDialog();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: $e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _startPolling(String reference) {
    _timer?.cancel();
    final settings = Provider.of<SettingsProvider>(context, listen: false);

    _timer = Timer.periodic(const Duration(seconds: 5), (timer) async {
      try {
        final response = await http.get(
          Uri.parse('${AnalyticsService.baseUrl}/api/payments/status/$reference/'),
          headers: {'Authorization': 'Token ${settings.authToken}'},
        );

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          if (data['status'] == 'completed') {
            timer.cancel();
            await settings.setSubscriptionStatus(true);

            if (!mounted) return;
            if (Navigator.canPop(context)) Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Payment successful! Choir Pass unlocked.')),
            );
            Navigator.pop(context, true);
          } else if (data['status'] == 'failed') {
            timer.cancel();
            if (!mounted) return;
            if (Navigator.canPop(context)) Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Payment failed or was cancelled.'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        }
      } catch (e) {
        debugPrint('Polling error: $e');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choir & Community Pass')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: const LinearGradient(
                    colors: [AppTheme.zecBlue, AppTheme.zecDarkBlue],
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(Icons.mic_rounded, color: AppTheme.zecGold, size: 40),
                    const SizedBox(height: 8),
                    Text(
                      'MWK ${amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Unlock unlimited hymn recording & community playback.\nSupports Zambezi Evangelical Church (Mitsidi Synod) & app development.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text('Select Plan', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'monthly', label: Text('Monthly (MWK 1,000)')),
                  ButtonSegment(value: 'yearly', label: Text('Yearly (MWK 5,000)')),
                ],
                selected: {selectedPlan},
                onSelectionChanged: (sel) => setState(() => selectedPlan = sel.first),
              ),
              const SizedBox(height: 20),

              const Text('Select Payment Method', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              ...paymentMethods.map((method) {
                final String methodValue = method['value'] as String;
                final String methodName = method['name'] as String;
                final IconData methodIcon = method['icon'] as IconData;
                final isSelected = selectedMethod == methodValue;

                return GestureDetector(
                  onTap: () => setState(() => selectedMethod = methodValue),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? AppTheme.zecBlue : Colors.grey.withOpacity(0.35),
                        width: isSelected ? 2 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(methodIcon, color: AppTheme.zecBlue),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            methodName,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Icon(
                          isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: isSelected ? AppTheme.zecBlue : Colors.grey,
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 12),

              if (isMobile) ...[
                TextFormField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: 'Account Holder Name',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  validator: (val) =>
                      (val == null || val.trim().isEmpty) ? 'Full name required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'Mobile Money Number (e.g. 0991234567 / 0881234567)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  validator: (val) =>
                      (val == null || val.trim().isEmpty) ? 'Phone number required' : null,
                ),
                const SizedBox(height: 20),
              ],

              SizedBox(
                height: 52,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.zecBlue,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: loading ? null : initiatePayment,
                  child: loading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          'Pay MWK ${amount.toStringAsFixed(0)} Now',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 14),
              const Center(
                child: Text(
                  'Secured by PayChangu',
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}