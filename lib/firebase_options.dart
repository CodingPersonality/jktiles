// File generated for FlutterFire configuration of JKtiles (jktiles-app-2026).
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

/// Default [FirebaseOptions] for use with your Firebase apps.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDaURy5xIWCVQ-eN1pPsoUnB6a6knWnaiE',
    appId: '1:906604867456:android:4785412e28504c061f9b65',
    messagingSenderId: '906604867456',
    projectId: 'jktiles-app-2026',
    storageBucket: 'jktiles-app-2026.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDwxp5FyzUVFfXxhKYRSrq58qwwXi5s81c',
    appId: '1:906604867456:ios:dad8542c5562993d1f9b65',
    messagingSenderId: '906604867456',
    projectId: 'jktiles-app-2026',
    storageBucket: 'jktiles-app-2026.firebasestorage.app',
    iosBundleId: 'com.jktiles.jktiles',
  );
}
