import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _user;
  String? _userName;
  String? _userEmail;
  String? _userAvatar;
  String? _userPhone;
  bool _isLoggedIn = false;

  AuthService() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
    _initializeGoogleSignIn();
  }

  Future<void> _initializeGoogleSignIn() async {
    try {
      await GoogleSignIn.instance.initialize();
    } catch (e) {
      print('Error initializing Google Sign-In: $e');
    }
  }

  // Getters with null safety
  bool get isLoggedIn => _user != null;
  User? get user => _user;
  String? get userAvatar => _userAvatar;
  String get userName => _userName ?? _user?.displayName ?? 'User';
  String get userId => _user?.uid ?? '';
  String get userEmail => _userEmail ?? _user?.email ?? '';
  String get userPhone => _userPhone ?? '';

  void _onAuthStateChanged(User? user) async {
    _user = user;
    _isLoggedIn = user != null;

    if (user != null) {
      await _loadUserData(user.uid);
    } else {
      _userName = null;
      _userEmail = null;
      _userAvatar = null;
      _userPhone = null;
    }

    notifyListeners();
  }

  Future<void> _loadUserData(String uid) async {
    try {
      DocumentSnapshot doc = await _firestore
          .collection('users')
          .doc(uid)
          .get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        _userName = data?['name'] ?? _user?.displayName ?? 'User';
        _userEmail = data?['email'] ?? _user?.email;
        _userAvatar = data?['avatarUrl'];
        _userPhone = data?['phone'] ?? '';
      } else {
        // Create user document if it doesn't exist (e.g., first time Google Login)
        await _firestore.collection('users').doc(uid).set({
          'name': _user?.displayName ?? 'User',
          'email': _user?.email,
          'phone': '',
          'createdAt': FieldValue.serverTimestamp(),
          'avatarUrl': _user?.photoURL,
        });
        _userName = _user?.displayName ?? 'User';
        _userEmail = _user?.email;
        _userPhone = '';
        _userAvatar = _user?.photoURL;
      }
    } catch (e) {
      print('Error loading user data: $e');
      _userName = _user?.displayName ?? 'User';
      _userEmail = _user?.email;
      _userAvatar = _user?.photoURL;
      _userPhone = '';
    }
  }

  // Sign in with Facebook
  Future<UserCredential?> signInWithFacebook() async {
    try {
      // Trigger the sign-in flow
      final LoginResult result = await FacebookAuth.instance.login(
        permissions: ['public_profile', 'email'],
      );

      if (result.status == LoginStatus.success) {
        // Create a credential from the access token
        final OAuthCredential credential = FacebookAuthProvider.credential(
          result.accessToken!.tokenString,
        );

        // Sign in to Firebase with the credential
        final UserCredential userCredential =
            await _auth.signInWithCredential(credential);

        if (userCredential.user != null) {
          // Check if user exists in Firestore
          final userDoc = await _firestore
              .collection('users')
              .doc(userCredential.user!.uid)
              .get();

          if (!userDoc.exists) {
            // New user from Facebook
            await _firestore.collection('users').doc(userCredential.user!.uid).set({
              'uid': userCredential.user!.uid,
              'email': userCredential.user!.email,
              'displayName': userCredential.user!.displayName,
              'photoURL': userCredential.user!.photoURL,
              'createdAt': FieldValue.serverTimestamp(),
              'provider': 'facebook',
            });
          }

          await _loadUserData(userCredential.user!.uid);
          notifyListeners();
        }

        return userCredential;
      } else {
        print('Facebook login failed: ${result.message}');
        return null;
      }
    } catch (e) {
      print('Error during Facebook sign-in: $e');
      return null;
    }
  }

  // Google Sign-In
  Future<bool> signInWithGoogle() async {
    try {
      final GoogleSignInAccount googleUser = await GoogleSignIn.instance.authenticate();
      if (googleUser == null) return false;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: null, // accessToken is no longer on GoogleSignInAuthentication in 7.x
        idToken: googleAuth.idToken,
      );

      final UserCredential result = await _auth.signInWithCredential(credential);
      _user = result.user;
      
      if (_user != null) {
        await _loadUserData(_user!.uid);
      }
      
      _isLoggedIn = true;
      notifyListeners();
      return true;
    } catch (e) {
      print('Google Sign-In error: $e');
      return false;
    }
  }

  // Method to update phone number
  Future<bool> updatePhoneNumber(String phone) async {
    if (_user == null) return false;

    try {
      await _firestore.collection('users').doc(_user!.uid).update({
        'phone': phone,
      });
      _userPhone = phone;
      notifyListeners();
      return true;
    } catch (e) {
      print('Error updating phone: $e');
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      _user = result.user;
      _isLoggedIn = true;
      notifyListeners();
      return true;
    } on FirebaseAuthException catch (e) {
      print('Login error: ${e.message}');
      return false;
    } catch (e) {
      print('Login error: $e');
      return false;
    }
  }

  Future<bool> register(String name, String email, String password, String phone) async {
    try {
      // Create user in Firebase Auth
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      User? user = result.user;
      if (user != null) {
        // Save additional user data in Firestore
        await _firestore.collection('users').doc(user.uid).set({
          'name': name.trim(),
          'email': email.trim(),
          'phone': phone.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'avatarUrl': null,
        });

        // Update display name in Auth
        await user.updateDisplayName(name.trim());
        await user.reload();

        _user = user;
        _userName = name;
        _userEmail = email;
        _userPhone = phone;
        _isLoggedIn = true;
        notifyListeners();
      }

      return true;
    } on FirebaseAuthException catch (e) {
      print('Registration error: ${e.message}');
      return false;
    } catch (e) {
      print('Registration error: $e');
      return false;
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
    await GoogleSignIn.instance.signOut();
    _user = null;
    _userName = null;
    _userEmail = null;
    _userAvatar = null;
    _userPhone = null;
    _isLoggedIn = false;
    notifyListeners();
  }
}
