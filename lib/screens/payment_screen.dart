import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../services/chat_service.dart';
import '../services/auth_service.dart';
import 'payment_bill_screen.dart';

class PaymentScreen extends StatefulWidget {
  final String conversationId;
  final String productTitle;
  final double amount;
  final String buyerId;

  const PaymentScreen({
    super.key,
    required this.conversationId,
    required this.productTitle,
    required this.amount,
    required this.buyerId,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  bool _isProcessing = false;
  String? _selectedMethod = 'UPI';

  final List<Map<String, dynamic>> _paymentMethods = [
    {'name': 'UPI', 'icon': Icons.account_balance_wallet, 'subtitle': 'Google Pay, PhonePe, Paytm'},
    {'name': 'Credit/Debit Card', 'icon': Icons.credit_card, 'subtitle': 'Visa, Mastercard, RuPay'},
    {'name': 'Net Banking', 'icon': Icons.account_balance, 'subtitle': 'All major Indian banks'},
  ];

  Future<void> _processPayment() async {
    setState(() => _isProcessing = true);

    // Mock processing delay
    await Future.delayed(const Duration(seconds: 2));

    try {
      final chatService = Provider.of<ChatService>(context, listen: false);
      final authService = Provider.of<AuthService>(context, listen: false);
      await chatService.completePayment(
        conversationId: widget.conversationId,
        buyerId: widget.buyerId,
        buyerName: authService.userName ?? 'Buyer',
        buyerEmail: authService.userEmail ?? '',
        buyerPhone: authService.userPhone ?? '',
        amount: widget.amount,
      );

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            title: const Text('Payment Successful'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle, color: Colors.green, size: 64),
                const SizedBox(height: 16),
                Text(
                  'Your payment of ₹${widget.amount.toStringAsFixed(0)} for "${widget.productTitle}" has been processed successfully.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context); // Close dialog
                  _navigateToBill();
                },
                child: const Text('View Bill'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context); // Close dialog
                  Navigator.pop(context, true); // Go back to Chat with success flag
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
                child: const Text('Back to Chat'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Payment Gateway', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order Summary
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue[100]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order Summary', style: TextStyle(fontSize: 14, color: Colors.blue[700], fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(widget.productTitle, style: const TextStyle(fontWeight: FontWeight.w500)),
                      ),
                      Text('₹${widget.amount.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text('Select Payment Method', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            ..._paymentMethods.map((method) => Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                border: Border.all(
                  color: _selectedMethod == method['name'] ? Colors.blue : Colors.grey[300]!,
                  width: _selectedMethod == method['name'] ? 2 : 1,
                ),
                borderRadius: BorderRadius.circular(12),
                color: _selectedMethod == method['name'] ? Colors.blue[50]?.withOpacity(0.3) : Colors.white,
              ),
              child: ListTile(
                leading: Icon(method['icon'] as IconData, color: _selectedMethod == method['name'] ? Colors.blue : Colors.grey[600]),
                title: Text(method['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(method['subtitle'] as String, style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                trailing: Radio<String>(
                  value: method['name'] as String,
                  groupValue: _selectedMethod,
                  onChanged: (value) => setState(() => _selectedMethod = value),
                  activeColor: Colors.blue,
                ),
                onTap: () => setState(() => _selectedMethod = method['name'] as String),
              ),
            )),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isProcessing ? null : _processPayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue[600],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        'Pay ₹${widget.amount.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.security, size: 16, color: Colors.grey[500]),
                  const SizedBox(width: 8),
                  Text('Secure Payment processed by ClearDeal Pay', style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToBill() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PaymentBillScreen(
          conversationId: widget.conversationId,
        ),
      ),
    );
  }
}
