// Este archivo debe ser generado automáticamente usando Firebase CLI
// Sigue las instrucciones en el README.md para configurar Firebase

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDyWS1X6EkgXdpo1o7VFfeMsVnkup9gYQ4',
    appId: '1:505265587453:web:976f0b5337974ba38fea94',
    messagingSenderId: '505265587453',
    projectId: 'multas-c2fed',
    authDomain: 'multas-c2fed.firebaseapp.com',
    storageBucket: 'multas-c2fed.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCiKRy8e7oE6AcQ0c0_w_-bqbj-ONCeapM',
    appId: '1:505265587453:android:b3498d955444115d8fea94',
    messagingSenderId: '505265587453',
    projectId: 'multas-c2fed',
    storageBucket: 'multas-c2fed.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAk5ANpiU1M6hceC98XlRezOKhdfldidXE',
    appId: '1:505265587453:ios:d6d090edbdd5b2c68fea94',
    messagingSenderId: '505265587453',
    projectId: 'multas-c2fed',
    storageBucket: 'multas-c2fed.firebasestorage.app',
    iosBundleId: 'com.multas.app',
  );

}