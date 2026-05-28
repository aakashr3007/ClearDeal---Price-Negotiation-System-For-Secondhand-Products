import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PriceHistoryWidget extends StatelessWidget {
  final String productId;

  const PriceHistoryWidget({super.key, required this.productId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('listings')
          .doc(productId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;
        final priceHistory = data?['priceHistory'] as List? ?? [];
        final currentPrice = data?['currentHighestBid'] ?? data?['price'] ?? 0;

        return Card(
          margin: const EdgeInsets.all(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.history, color: Colors.blue),
                    const SizedBox(width: 8),
                    const Text(
                      'Price History',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Current: ₹${currentPrice.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (priceHistory.isEmpty)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No price history yet'),
                    ),
                  )
                else
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: priceHistory.length,
                    itemBuilder: (context, index) {
                      final entry = priceHistory[index];
                      final price = entry['price']?.toDouble() ?? 0;
                      final timestamp = entry['timestamp'] as Timestamp?;
                      final type = entry['type'] ?? 'update';
                      final userName = entry['userName'] ?? 'Unknown';

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: type == 'agreed'
                              ? Colors.green
                              : Colors.blue[100],
                          child: Icon(
                            type == 'agreed' ? Icons.check : Icons.attach_money,
                            color: type == 'agreed' ? Colors.white : Colors.blue,
                            size: 16,
                          ),
                        ),
                        title: Text('₹${price.toStringAsFixed(0)}'),
                        subtitle: Text(
                          timestamp != null
                              ? DateFormat('MMM d, yyyy h:mm a')
                                  .format(timestamp.toDate())
                              : 'Just now',
                        ),
                        trailing: Text(
                          userName,
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 12,
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}