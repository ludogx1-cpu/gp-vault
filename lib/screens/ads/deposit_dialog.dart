import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

/// Page that hands the payment over to FaucetPay, which only accepts a form
/// post. The details sit after the '#', so they are never sent to our web server.
/// Returns null when the amount is not a valid USDT amount.
Uri? adDepositUrl(String? uid, String amountText) {
  final amount = amountText.trim();
  if (uid == null || uid.isEmpty) return null;
  if (!RegExp(r'^\d{1,6}(\.\d{1,8})?$').hasMatch(amount)) return null;
  if (double.parse(amount) <= 0) return null;
  return Uri.parse('https://goldenpaw.dog/pay/ad-balance.html#amount=$amount&uid=${Uri.encodeComponent(uid)}');
}

class DepositDialog extends StatefulWidget {
  const DepositDialog({super.key});

  @override
  State<DepositDialog> createState() => _DepositDialogState();
}

class _DepositDialogState extends State<DepositDialog> {
  final TextEditingController _depositAmountController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _depositAmountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        "Deposit USDT",
        style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            "Enter the amount of Tether (USDT) to add to your Ad Balance. You pay from your FaucetPay USDT balance, and it shows here shortly after you pay.",
            style: TextStyle(fontSize: 13, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 15),
          TextField(
            controller: _depositAmountController,
            keyboardType: const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: InputDecoration(
              labelText: "Amount (USDT)",
              errorText: _error,
              errorMaxLines: 2,
              prefixIcon: const Icon(Icons.attach_money, color: Colors.green),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(10)),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
          onPressed: () {
            final user = FirebaseAuth.instance.currentUser;
            final uri = adDepositUrl(user?.uid, _depositAmountController.text);
            if (uri == null) {
              setState(() => _error = 'Enter an amount in USDT, such as 5 or 2.50');
              return;
            }
            launchUrl(uri, mode: LaunchMode.externalApplication);
            Navigator.pop(context);
          },
          child: const Text(
            "PAY WITH FAUCETPAY",
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
