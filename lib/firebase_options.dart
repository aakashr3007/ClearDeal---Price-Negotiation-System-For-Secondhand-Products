// lib/firebase_options.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA5i6DCa8QaNsqyl2ipGZolPbiP11pC8g8',
    appId: '1:296523467334:web:57c8eda5c3ad3d133f1847',
    messagingSenderId: '296523467334',
    projectId: 'cleardeal-app',
    authDomain: 'cleardeal-app.firebaseapp.com',
    storageBucket: 'cleardeal-app.firebasestorage.app',
    measurementId: 'G-M14PEHNKCG',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAyyxkF-IIle5uP07Abb-oz5-v-YE8UxL8',
    appId: '1:296523467334:android:78443a962951b1b13f1847',
    messagingSenderId: '296523467334',
    projectId: 'cleardeal-app',
    storageBucket: 'cleardeal-app.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAqIJrnALba-KEseoTlTeFflFISzFBxCfI',
    appId: '1:296523467334:ios:06e85a56a9ed7eeb3f1847',
    messagingSenderId: '296523467334',
    projectId: 'cleardeal-app',
    storageBucket: 'cleardeal-app.firebasestorage.app',
    iosBundleId: 'com.example.cleardeal',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyAqIJrnALba-KEseoTlTeFflFISzFBxCfI',
    appId: '1:296523467334:ios:06e85a56a9ed7eeb3f1847',
    messagingSenderId: '296523467334',
    projectId: 'cleardeal-app',
    storageBucket: 'cleardeal-app.firebasestorage.app',
    iosBundleId: 'com.example.cleardeal',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyA5i6DCa8QaNsqyl2ipGZolPbiP11pC8g8',
    appId: '1:296523467334:web:99a4a21d55817d023f1847',
    messagingSenderId: '296523467334',
    projectId: 'cleardeal-app',
    authDomain: 'cleardeal-app.firebaseapp.com',
    storageBucket: 'cleardeal-app.firebasestorage.app',
    measurementId: 'G-85Q4K4Y5Z6',
  );

}