import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../network/local_asset_config.dart';

/// Central Firebase bootstrap for the local-only MVP.
///
/// The emulator host is configurable so the same Flutter code can run on:
/// - Windows desktop: default 127.0.0.1
/// - Physical Android device: pass the laptop LAN IP with
///   --dart-define=FIREBASE_EMULATOR_HOST=192.168.x.x
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static const String projectId = 'demo-networking-p1';

  static const String emulatorHost = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '127.0.0.1',
  );

  /// FlutterFire maps loopback to `10.0.2.2` by default on Android. That alias
  /// is only valid in the Android Studio emulator, not on a physical phone
  /// using `adb reverse`. Override to `false` for USB reverse or LAN runs;
  /// leave enabled for the Android Studio emulator's standard loopback setup.
  static const bool automaticHostMapping = bool.fromEnvironment(
    'FIREBASE_EMULATOR_AUTOMATIC_HOST_MAPPING',
    defaultValue: true,
  );

  static const int authPort = 9099;
  static const int firestorePort = 8082;

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    if (kDebugMode) {
      final assetUri = Uri.tryParse(LocalAssetConfig.baseUrl);
      debugPrint(
        '[local-config] project=$projectId '
        'auth=$emulatorHost:$authPort firestore=$emulatorHost:$firestorePort '
        'functions=${ApiConfig.baseUrl} '
        'asset=${assetUri?.host ?? "unset"}:${assetUri?.port ?? 0} '
        'automaticHostMapping=$automaticHostMapping',
      );
    }

    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-api-key',
        appId: '1:1234567890:android:demo',
        messagingSenderId: '1234567890',
        projectId: projectId,
      ),
    );

    await FirebaseAuth.instance.useAuthEmulator(
      emulatorHost,
      authPort,
      automaticHostMapping: automaticHostMapping,
    );

    FirebaseFirestore.instance.useFirestoreEmulator(
      emulatorHost,
      firestorePort,
      automaticHostMapping: automaticHostMapping,
    );

    _initialized = true;
  }
}
