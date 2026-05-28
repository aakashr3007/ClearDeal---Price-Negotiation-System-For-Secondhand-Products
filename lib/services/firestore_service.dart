import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  final String listingsCollection = 'listings';

  // Create a new listing
  Future<String?> createListing({
    required String userId,
    required String userName,
    required String userEmail,
    required String userPhone,
    required String title,
    required String description,
    required double baseCost,
    required double platformFee,
    required double shipping,
    required double profit,
    required double taxes,
    required String category,
    required String location,
    required List<File> images,
  }) async {
    try {
      print('🚀 Starting createListing...');

      // Calculate total price
      double taxAmount = (baseCost + profit) * (taxes / 100);
      double platformAmount = (baseCost + profit) * (platformFee / 100);
      double totalPrice =
          baseCost + platformAmount + shipping + profit + taxAmount;

      // Upload images to Firebase Storage
      List<String> imageUrls = [];
      for (int i = 0; i < images.length; i++) {
        try {
          String fileName = '${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
          String path = 'listings/$userId/$fileName';
          Reference ref = _storage.ref().child(path);

          // Upload file
          await ref.putFile(images[i]);
          String imageUrl = await ref.getDownloadURL();
          imageUrls.add(imageUrl);

          print('✅ Image $i uploaded: $imageUrl');
        } catch (e) {
          print('❌ Error uploading image $i: $e');
          rethrow;
        }
      }

      // Create Firestore document
      final listingData = {
        'userId': userId,
        'userName': userName,
        'userEmail': userEmail,
        'userPhone': userPhone,
        'title': title,
        'description': description,
        'baseCost': baseCost,
        'platformFee': platformFee,
        'shipping': shipping,
        'profit': profit,
        'taxes': taxes,
        'totalPrice': totalPrice,
        'category': category,
        'location': location,
        'images': imageUrls,
        'status': 'active',
        'views': 0,
        'createdAt': FieldValue.serverTimestamp(),
      };

      DocumentReference docRef = await _firestore
          .collection(listingsCollection)
          .add(listingData);

      print('✅ Listing created with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      print('❌ Error in createListing: $e');
      return null;
    }
  }

  // Get all active listings
  Stream<QuerySnapshot> getActiveListings() {
    return _firestore
        .collection(listingsCollection)
        .where('status', isEqualTo: 'active')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Get listings by category
  Stream<QuerySnapshot> getListingsByCategory(String category) {
    Query query = _firestore
        .collection(listingsCollection)
        .where('status', isEqualTo: 'active');

    if (category != 'All') {
      query = query.where('category', isEqualTo: category);
    }

    return query.orderBy('createdAt', descending: true).snapshots();
  }

  // Get a single listing
  Future<DocumentSnapshot> getListing(String listingId) {
    return _firestore.collection(listingsCollection).doc(listingId).get();
  }

  // Get user's listings
  Stream<QuerySnapshot> getUserListings(String userId) {
    return _firestore
        .collection(listingsCollection)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // Update listing views
  Future<void> incrementViews(String listingId) async {
    await _firestore.collection(listingsCollection).doc(listingId).update({
      'views': FieldValue.increment(1),
    });
  }
}
