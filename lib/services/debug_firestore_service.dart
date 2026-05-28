import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class DebugFirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  
  final String listingsCollection = 'listings';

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
    print('\n${'🔴' * 40}');
    print('🔴 DEBUG FIRESTORE SERVICE - CREATE LISTING STARTED');
    print('🔴' * 40);
    
    try {
      // STEP 1: Print all input parameters
      print('\n📥 STEP 1: INPUT PARAMETERS');
      print('  userId: "$userId"');
      print('  userName: "$userName"');
      print('  userEmail: "$userEmail"');
      print('  userPhone: "$userPhone"');
      print('  title: "$title"');
      print('  description: "$description"');
      print('  baseCost: $baseCost');
      print('  platformFee: $platformFee');
      print('  shipping: $shipping');
      print('  profit: $profit');
      print('  taxes: $taxes');
      print('  category: "$category"');
      print('  location: "$location"');
      print('  images count: ${images.length}');

      // STEP 2: Validate inputs
      print('\n✅ STEP 2: VALIDATING INPUTS');
      
      if (userId.isEmpty) {
        print('❌ ERROR: userId is empty');
        return null;
      }
      print('  ✅ userId valid');
      
      if (title.isEmpty) {
        print('❌ ERROR: title is empty');
        return null;
      }
      print('  ✅ title valid');
      
      if (category.isEmpty) {
        print('❌ ERROR: category is empty');
        return null;
      }
      print('  ✅ category valid');
      
      if (location.isEmpty) {
        print('❌ ERROR: location is empty');
        return null;
      }
      print('  ✅ location valid');
      
      if (images.isEmpty) {
        print('❌ ERROR: No images provided');
        return null;
      }
      print('  ✅ images count valid');

      // STEP 3: Calculate total price
      print('\n💰 STEP 3: CALCULATING TOTAL PRICE');
      double taxAmount = (baseCost + profit) * (taxes / 100);
      double platformAmount = (baseCost + profit) * (platformFee / 100);
      double totalPrice = baseCost + platformAmount + shipping + profit + taxAmount;
      print('  taxAmount: $taxAmount');
      print('  platformAmount: $platformAmount');
      print('  totalPrice: $totalPrice');

      // STEP 4: Test Firebase Connection
      print('\n🔌 STEP 4: TESTING FIREBASE CONNECTION');
      
      // Test Firestore
      try {
        print('  Testing Firestore write...');
        await _firestore.collection('test').doc('test').set({
          'timestamp': FieldValue.serverTimestamp(),
          'message': 'test connection'
        });
        print('  ✅ Firestore connection OK');
        
        // Clean up test document
        await _firestore.collection('test').doc('test').delete();
        print('  ✅ Test document cleaned up');
      } catch (e) {
        print('  ❌ Firestore connection FAILED: $e');
        print('  ❌ This is likely the problem!');
        return null;
      }

      // Test Storage
      try {
        print('  Testing Storage write...');
        final testRef = _storage.ref('test_connection.txt');
        await testRef.putString('test connection');
        print('  ✅ Storage connection OK');
        
        // Get download URL
        final testUrl = await testRef.getDownloadURL();
        print('  ✅ Test URL: $testUrl');
        
        // Clean up test file
        await testRef.delete();
        print('  ✅ Test file cleaned up');
      } catch (e) {
        print('  ❌ Storage connection FAILED: $e');
        print('  ❌ This is likely the problem!');
        return null;
      }

      // STEP 5: Upload images to Firebase Storage
      print('\n📤 STEP 5: UPLOADING IMAGES TO STORAGE');
      List<String> imageUrls = [];
      
      for (int i = 0; i < images.length; i++) {
        print('\n  --- Image $i of ${images.length} ---');
        try {
          final file = images[i];
          
          // Check if file exists
          print('    Checking file: ${file.path}');
          if (!await file.exists()) {
            print('    ❌ Image file does not exist');
            throw Exception('Image file ${file.path} does not exist');
          }
          print('    ✅ File exists');
          
          // Check file size
          final fileSize = await file.length();
          print('    File size: ${(fileSize / 1024).toStringAsFixed(2)} KB');
          
          if (fileSize > 5 * 1024 * 1024) {
            print('    ❌ File too large: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
            throw Exception('Image $i is too large (max 5MB)');
          }
          print('    ✅ File size OK');
          
          // Create unique filename
          String fileName = '${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
          String storagePath = 'listings/$userId/$fileName';
          print('    Storage path: $storagePath');
          
          // Get reference
          Reference ref = _storage.ref().child(storagePath);
          print('    ✅ Reference created');
          
          // Upload file
          print('    ⏳ Uploading...');
          await ref.putFile(file);
          print('    ✅ Upload complete');
          
          // Get download URL
          print('    Getting download URL...');
          String imageUrl = await ref.getDownloadURL();
          print('    ✅ URL: $imageUrl');
          
          imageUrls.add(imageUrl);
          print('    ✅ Image $i processed successfully');
          
        } catch (e) {
          print('    ❌ ERROR uploading image $i: $e');
          print('    Stack trace: ${StackTrace.current}');
          return null;
        }
      }
      
      print('\n✅ All ${imageUrls.length} images uploaded successfully');
      print('📸 Image URLs: $imageUrls');

      // STEP 6: Create Firestore document
      print('\n📝 STEP 6: CREATING FIRESTORE DOCUMENT');
      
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
      
      print('  Firestore data prepared:');
      listingData.forEach((key, value) {
        if (key != 'images') {
          print('    $key: $value');
        } else {
          print('    $key: [${(value as List).length} images]');
        }
      });
      
      // Add to Firestore
      print('  Adding document to Firestore...');
      DocumentReference docRef = await _firestore
          .collection(listingsCollection)
          .add(listingData);
      
      print('  ✅ Document added with ID: ${docRef.id}');
      
      // Verify document was created
      print('  Verifying document...');
      final doc = await docRef.get();
      if (doc.exists) {
        print('  ✅ Document verified in Firestore');
      } else {
        print('  ❌ Document not found after creation!');
        return null;
      }
      
      print('\n${'✅' * 40}');
      print('✅✅✅ SUCCESS! Listing created with ID: ${docRef.id} ✅✅✅');
      print('✅' * 40 + '\n');
      
      return docRef.id;
      
    } catch (e) {
      print('\n${'❌' * 40}');
      print('❌❌❌ CATASTROPHIC ERROR ❌❌❌');
      print('❌' * 40);
      print('Error type: ${e.runtimeType}');
      print('Error message: $e');
      print('Stack trace: ${StackTrace.current}');
      return null;
    }
  }

  // Get all active listings
  Stream<QuerySnapshot> getActiveListings() {
    print('📡 Fetching active listings...');
    try {
      return _firestore
          .collection(listingsCollection)
          .where('status', isEqualTo: 'active')
          .orderBy('createdAt', descending: true)
          .snapshots();
    } catch (e) {
      print('❌ Error in getActiveListings: $e');
      rethrow;
    }
  }

  // Get listings by category
  Stream<QuerySnapshot> getListingsByCategory(String category) {
    print('📡 Fetching listings for category: $category');
    try {
      Query query = _firestore
          .collection(listingsCollection)
          .where('status', isEqualTo: 'active');
      
      if (category != 'All') {
        query = query.where('category', isEqualTo: category);
      }
      
      return query.orderBy('createdAt', descending: true).snapshots();
    } catch (e) {
      print('❌ Error in getListingsByCategory: $e');
      rethrow;
    }
  }
}