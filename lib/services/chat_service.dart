import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Create a new conversation
  Future<String> createConversation({
    required String productId,
    required String productTitle,
    required String productImage,
    required double initialPrice,
    required String sellerId,
    required String sellerName,
    required String buyerId,
    required String buyerName,
  }) async {
    try {
      // Check if conversation already exists
      final existingConv = await _firestore
          .collection('conversations')
          .where('productId', isEqualTo: productId)
          .where('participants', arrayContains: buyerId)
          .limit(1)
          .get();

      if (existingConv.docs.isNotEmpty) {
        return existingConv.docs.first.id;
      }

      // Create new conversation
      final conversationRef = await _firestore.collection('conversations').add({
        'productId': productId,
        'productTitle': productTitle,
        'productImage': productImage,
        'initialPrice': initialPrice,
        'currentPrice': initialPrice,
        'sellerId': sellerId,
        'sellerName': sellerName,
        'buyerId': buyerId,
        'buyerName': buyerName,
        'participants': [sellerId, buyerId],
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'active', // active, price_agreed, completed
        'agreedPrice': null,
        'agreedAt': null,
        'priceHistory': [
          {
            'price': initialPrice,
            'timestamp': Timestamp.now(),
            'type': 'initial',
            'userId': sellerId,
            'userName': sellerName,
          },
        ],
        'unreadCounts': {sellerId: 0, buyerId: 0},
      });

      return conversationRef.id;
    } catch (e) {
      print('Error creating conversation: $e');
      rethrow;
    }
  }

  Future<void> sendMessage({
    required String conversationId,
    required String senderId,
    required String senderName,
    required String message,
    double? proposedPrice,
    String? imageUrl,
  }) async {
    try {
      // Check if either party has blocked the other
      final conversationDoc = await _firestore
          .collection('conversations')
          .doc(conversationId)
          .get();
      
      final participants = List<String>.from(
        conversationDoc.data()?['participants'] ?? [],
      );
      final receiverId = participants.firstWhere(
        (id) => id != senderId,
        orElse: () => '',
      );

      final blockedBy = List<String>.from(conversationDoc.data()?['blockedBy'] ?? []);
      if (blockedBy.isNotEmpty) {
        throw Exception('Messaging is disabled because a participant is blocked.');
      }

      final messageData = {
        'senderId': senderId,
        'senderName': senderName,
        'message': message,
        'imageUrl': imageUrl,
        'timestamp': FieldValue.serverTimestamp(),
        'type': imageUrl != null
            ? 'image'
            : (proposedPrice != null ? 'price_proposal' : 'text'),
        'proposedPrice': proposedPrice,
        'isAccepted': false,
      };

      // Add message to subcollection
      await _firestore
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .add(messageData);

      // Update conversation last message and increment unread count for receiver
      await _firestore.collection('conversations').doc(conversationId).update({
        'lastMessage': imageUrl != null
            ? '📷 Photo'
            : (proposedPrice != null
                ? '💰 Proposed price: ₹${proposedPrice.toStringAsFixed(0)}'
                : message),
        'lastMessageTime': FieldValue.serverTimestamp(),
        if (receiverId.isNotEmpty)
          'unreadCounts.$receiverId': FieldValue.increment(1),
      });

      // If it's a price proposal, add to price history and update product listing bids
      if (proposedPrice != null) {
        final conversationData = conversationDoc.data();
        final productId = conversationData?['productId'];
        final buyerId = conversationData?['buyerId'] ?? '';
        final buyerName = conversationData?['buyerName'] ?? 'Buyer';

        final priceHistory = List<Map<String, dynamic>>.from(
          conversationData?['priceHistory'] ?? [],
        );

        priceHistory.add({
          'price': proposedPrice,
          'timestamp': Timestamp.now(),
          'type': 'proposal',
          'userId': senderId,
          'userName': senderName,
        });

        await _firestore.collection('conversations').doc(conversationId).update(
          {'priceHistory': priceHistory},
        );

        // Update the product listing with the new proposal as a bid ONLY if sent by the buyer
        if (productId != null && senderId != (conversationData?['sellerId'] ?? '')) {
          final listingDoc = await _firestore.collection('listings').doc(productId).get();
          final listingData = listingDoc.data();
          final currentHighest = (listingData?['currentHighestBid'] ?? 0).toDouble();

          final Map<String, dynamic> updateData = {
            'bids': FieldValue.arrayUnion([
              {
                'bidderId': buyerId,
                'bidderName': buyerName,
                'bidAmount': proposedPrice,
                'time': Timestamp.now(),
                'bidderAvatar': buyerName.isNotEmpty ? buyerName[0].toUpperCase() : 'B',
                'isAccepted': false,
              },
            ]),
          };

          // Update current highest bid if this one is higher
          if (proposedPrice > currentHighest) {
            updateData['currentHighestBid'] = proposedPrice;
          }

          await _firestore.collection('listings').doc(productId).update(updateData);
        }
      }

      notifyListeners();
    } catch (e) {
      print('Error sending message: $e');
      rethrow;
    }
  }

  // Block a user in a specific conversation
  Future<void> blockUser(String conversationId, String userId) async {
    try {
      await _firestore.collection('conversations').doc(conversationId).update({
        'blockedBy': FieldValue.arrayUnion([userId]),
      });
      notifyListeners();
    } catch (e) {
      print('Error blocking user: $e');
      rethrow;
    }
  }

  // Unblock a user in a specific conversation
  Future<void> unblockUser(String conversationId, String userId) async {
    try {
      await _firestore.collection('conversations').doc(conversationId).update({
        'blockedBy': FieldValue.arrayRemove([userId]),
      });
      notifyListeners();
    } catch (e) {
      print('Error unblocking user: $e');
      rethrow;
    }
  }

  // Accept a price proposal
  Future<void> acceptPrice({
    required String conversationId,
    required double acceptedPrice,
    required String acceptedBy,
  }) async {
    try {
      final conversationRef = _firestore
          .collection('conversations')
          .doc(conversationId);

      await conversationRef.update({
        'currentPrice': acceptedPrice,
        'agreedPrice': acceptedPrice,
        'agreedAt': FieldValue.serverTimestamp(),
        'status': 'price_agreed',
        'priceAgreedBy': acceptedBy,
      });

      // Add acceptance message
      await sendMessage(
        conversationId: conversationId,
        senderId: acceptedBy,
        senderName: 'System',
        message:
            '✅ Price of ₹${acceptedPrice.toStringAsFixed(0)} has been accepted!',
      );

      // Update the product listing with the new agreed price (transparent to all)
      final conversationDoc = await conversationRef.get();
      final productId = conversationDoc.data()?['productId'];
      final buyerId = conversationDoc.data()?['buyerId'] ?? '';
      final buyerName = conversationDoc.data()?['buyerName'] ?? 'Buyer';

      if (productId != null) {
        final listingRef = _firestore.collection('listings').doc(productId);
        final listingSnapshot = await listingRef.get();
        final listingData = listingSnapshot.data() ?? {};
        final List<dynamic> bids = List.from(listingData['bids'] ?? []);

        // Update the specific bid in the listing to mark it as accepted
        bool bidFound = false;
        for (var i = 0; i < bids.length; i++) {
          if (bids[i]['bidderId'] == buyerId &&
              (bids[i]['bidAmount'] as num).toDouble() == acceptedPrice) {
            bids[i]['isAccepted'] = true;
            bidFound = true;
            break;
          }
        }

        // If not found (unlikely), add it as an accepted bid
        if (!bidFound) {
          bids.add({
            'bidderId': buyerId,
            'bidderName': buyerName,
            'bidAmount': acceptedPrice,
            'time': Timestamp.now(),
            'bidderAvatar': buyerName.isNotEmpty ? buyerName[0].toUpperCase() : 'B',
            'isAccepted': true,
          });
        }

        await listingRef.update({
          'currentHighestBid': acceptedPrice,
          'lastAgreedPrice': acceptedPrice,
          'bids': bids,
          'priceHistory': FieldValue.arrayUnion([
            {
              'price': acceptedPrice,
              'timestamp': Timestamp.now(),
              'agreedBy': acceptedBy,
              'buyerId': buyerId,
              'buyerName': buyerName,
            },
          ]),
        });
      }

      notifyListeners();
    } catch (e) {
      print('Error accepting price: $e');
      rethrow;
    }
  }

  // Decline a price proposal
  Future<void> declinePrice({
    required String conversationId,
    required double declinedPrice,
    required String declinedBy,
  }) async {
    try {
      final conversationRef = _firestore
          .collection('conversations')
          .doc(conversationId);

      // Add decline message
      await sendMessage(
        conversationId: conversationId,
        senderId: declinedBy,
        senderName: 'System',
        message:
            '❌ Offer of ₹${declinedPrice.toStringAsFixed(0)} has been declined.',
      );

      notifyListeners();
    } catch (e) {
      print('Error declining price: $e');
      rethrow;
    }
  }

  // Complete payment for a conversation
  Future<void> completePayment({
    required String conversationId,
    required String buyerId,
    required String buyerName,
    required String buyerEmail,
    required String buyerPhone,
    required double amount,
  }) async {
    try {
      final conversationRef = _firestore.collection('conversations').doc(conversationId);
      final now = DateTime.now();
      
      final paymentDetails = {
        'buyerName': buyerName,
        'buyerEmail': buyerEmail,
        'buyerPhone': buyerPhone,
        'amount': amount,
        'timestamp': Timestamp.fromDate(now),
        'transactionId': 'TXN${now.millisecondsSinceEpoch}',
      };

      await conversationRef.update({
        'status': 'payment_completed',
        'paymentAt': FieldValue.serverTimestamp(),
        'paidAmount': amount,
        'paymentDetails': paymentDetails,
      });

      // Add payment success message
      await sendMessage(
        conversationId: conversationId,
        senderId: 'system',
        senderName: 'System',
        message: '💳 Payment completed - deal finalized',
      );

      // Update product status to sold
      final conversationDoc = await conversationRef.get();
      if (conversationDoc.exists) {
        final productId = conversationDoc.get('productId');
        if (productId != null) {
          await _firestore.collection('listings').doc(productId).update({
            'status': 'sold',
            'soldAt': FieldValue.serverTimestamp(),
          });
        }

        // Trigger notification for buyer
        final buyerId = conversationDoc.get('buyerId');
        final sellerName = conversationDoc.get('sellerName');
        final productTitle = conversationDoc.get('productTitle');
        await addNotification(
          userId: buyerId,
          title: 'Purchase Successful!',
          body: 'You have successfully purchased $productTitle from $sellerName.',
          type: 'sold',
          relatedId: productId,
        );
        
        // Trigger notification for seller
        final sellerId = conversationDoc.get('sellerId');
        final buyerName = conversationDoc.get('buyerName');
        await addNotification(
          userId: sellerId,
          title: 'Product Sold!',
          body: '$buyerName has purchased your product: $productTitle.',
          type: 'sold',
          relatedId: productId,
        );
      }

      notifyListeners();
    } catch (e) {
      print('Error completing payment: $e');
      rethrow;
    }
  }

  // Get messages stream
  Stream<QuerySnapshot> getMessages(String conversationId) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .orderBy('timestamp', descending: false)
        .snapshots();
  }

  // Get conversations for a user
  Stream<QuerySnapshot> getUserConversations(String userId) {
    return _firestore
        .collection('conversations')
        .where('participants', arrayContains: userId)
        .snapshots();
  }

  // Get price history for a product (transparent to all)
  Stream<DocumentSnapshot> getProductPriceHistory(String productId) {
    return _firestore.collection('listings').doc(productId).snapshots();
  }

  // Get conversation details
  Future<DocumentSnapshot> getConversation(String conversationId) async {
    return await _firestore
        .collection('conversations')
        .doc(conversationId)
        .get();
  }

  Future<Object?> createOrGetConversation({
    required String productId,
    required String productTitle,
    required String productImage,
    required String buyerId,
    required String buyerName,
    required String sellerId,
    required String sellerName,
  }) async {
    return null;
  }

  void getUnreadCount(String userId) {}

  // Reset unread count for a specific conversation for the current user
  Future<void> resetUnreadCount(String conversationId, String userId) async {
    try {
      await _firestore.collection('conversations').doc(conversationId).update({
        'unreadCounts.$userId': 0,
      });
    } catch (e) {
      print('Error resetting unread count: $e');
    }
  }

  // Add a review for a product
  Future<void> addReview({
    required String productId,
    required String userId,
    required String userName,
    required double rating,
    required String comment,
  }) async {
    try {
      await _firestore
          .collection('listings')
          .doc(productId)
          .collection('reviews')
          .add({
        'userId': userId,
        'userName': userName,
        'rating': rating,
        'comment': comment,
        'timestamp': FieldValue.serverTimestamp(),
      });

      // Update average rating and review count on the listing
      final listingRef = _firestore.collection('listings').doc(productId);
      await _firestore.runTransaction((transaction) async {
        final snapshot = await transaction.get(listingRef);
        if (snapshot.exists) {
          final data = snapshot.data() as Map<String, dynamic>;
          final currentRating = (data['rating'] ?? 0).toDouble();
          final currentReviews = (data['reviews'] ?? 0).toInt();

          final newReviews = currentReviews + 1;
          final newRating = ((currentRating * currentReviews) + rating) / newReviews;

          transaction.update(listingRef, {
            'rating': newRating,
            'reviews': newReviews,
          });
        }
      });

      notifyListeners();
    } catch (e) {
      print('Error adding review: $e');
      rethrow;
    }
  }

  // Get reviews for a product
  Stream<QuerySnapshot> getReviews(String productId) {
    return _firestore
        .collection('listings')
        .doc(productId)
        .collection('reviews')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Add system notification
  Future<void> addNotification({
    required String userId,
    required String title,
    required String body,
    required String type,
    String? relatedId,
  }) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .add({
        'title': title,
        'body': body,
        'type': type,
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'relatedId': relatedId,
      });
    } catch (e) {
      print('Error adding notification: $e');
    }
  }

  // Get notifications stream
  Stream<QuerySnapshot> getNotifications(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Delete (unsend) a message
  Future<void> deleteMessage(String conversationId, String messageId) async {
    try {
      await _firestore
          .collection('conversations')
          .doc(conversationId)
          .collection('messages')
          .doc(messageId)
          .delete();
      notifyListeners();
    } catch (e) {
      print('Error deleting message: $e');
      rethrow;
    }
  }

  // Mark notification as read
  Future<void> markNotificationAsRead(String userId, String notificationId) async {
    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      print('Error marking notification as read: $e');
    }
  }
}
