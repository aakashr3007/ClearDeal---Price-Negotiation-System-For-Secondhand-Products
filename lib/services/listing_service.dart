import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ListingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final String listingsCollection = 'listings';

  /// Save a new listing to Firestore with Cloudinary image URLs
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
    required double totalPrice,
    required String category,
    required String location,
    required List<String> imageUrls, // Cloudinary URLs
  }) async {
    try {
      // Create listing data object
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
        'images': imageUrls, // Store Cloudinary URLs
        'imageCount': imageUrls.length,
        'status': 'active',
        'views': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Save to Firestore
      DocumentReference docRef = await _firestore
          .collection(listingsCollection)
          .add(listingData);

      print('✅ Listing saved to Firestore with ID: ${docRef.id}');
      print('📸 Images saved: ${imageUrls.length}');

      return docRef.id;
    } catch (e) {
      print('❌ Error saving listing to Firestore: $e');
      return null;
    }
  }

  /// Get all active listings
  Stream<QuerySnapshot> getActiveListings() {
    return _firestore
        .collection(listingsCollection)
        .where('status', whereIn: ['active', 'sold'])
        .snapshots();
  }

  /// Get listings by category
  Stream<QuerySnapshot> getListingsByCategory(String category) {
    Query query = _firestore
        .collection(listingsCollection)
        .where('status', isEqualTo: 'active');

    if (category != 'All') {
      query = query.where('category', isEqualTo: category);
    }

    // return query.orderBy('createdAt', descending: true).snapshots();
    return query.snapshots();
  }

  /// Get a single listing by ID
  Future<DocumentSnapshot> getListing(String listingId) {
    return _firestore.collection(listingsCollection).doc(listingId).get();
  }

  /// Get user's listings
  Stream<QuerySnapshot> getUserListings(String userId) {
    return _firestore
        .collection(listingsCollection)
        .where('userId', isEqualTo: userId)
        // .orderBy('createdAt', descending: true)
        .snapshots();
  }

  /// Update listing views
  Future<void> incrementViews(String listingId) async {
    try {
      await _firestore.collection(listingsCollection).doc(listingId).update({
        'views': FieldValue.increment(1),
      });
    } catch (e) {
      print('Error incrementing views: $e');
    }
  }

  /// Update listing status (active/sold/inactive)
  Future<void> updateListingStatus(String listingId, String status) async {
    try {
      await _firestore.collection(listingsCollection).doc(listingId).update({
        'status': status,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating listing status: $e');
    }
  }

  /// Delete a listing
  Future<void> deleteListing(String listingId) async {
    try {
      await _firestore.collection(listingsCollection).doc(listingId).delete();
      print('✅ Listing deleted: $listingId');
    } catch (e) {
      print('Error deleting listing: $e');
    }
  }
}
