import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final GlobalKey<ScaffoldMessengerState> customerScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

const FirebaseOptions _androidFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyD4z8dmtpYe6YhEhjYislo7B-irGCEE75E',
  appId: '1:88002030601:android:241a1113b621c515409cd8',
  messagingSenderId: '88002030601',
  projectId: 'zenzora-9b10c',
  storageBucket: 'zenzora-9b10c.firebasestorage.app',
  databaseURL: 'https://zenzora-9b10c-default-rtdb.firebaseio.com',
);

@pragma('vm:entry-point')
Future<void> customerFirebaseBackgroundHandler(RemoteMessage message) async {
  if (Platform.isAndroid) {
    await Firebase.initializeApp(options: _androidFirebaseOptions);
  }
}

class CustomerPushNotifications {
  static bool _initialized = false;
  static Future<void>? _initialization;

  static Future<void> initialize() {
    if (kIsWeb || !Platform.isAndroid || _initialized) {
      return Future<void>.value();
    }
    // Home can request registration at the same time startup initializes
    // push. Share one initialization future to avoid duplicate Firebase apps.
    return _initialization ??= _initialize();
  }

  static Future<void> _initialize() async {
    try {
      await Firebase.initializeApp(options: _androidFirebaseOptions);
      FirebaseMessaging.onBackgroundMessage(customerFirebaseBackgroundHandler);
      FirebaseMessaging.onMessage.listen((message) {
        final title = message.notification?.title ?? 'Zenzora update';
        final body = message.notification?.body ?? '';
        final text = body.isEmpty ? title : '$title: $body';
        customerScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(text)),
        );
      });
      FirebaseMessaging.onMessageOpenedApp.listen((message) {
        final title = message.notification?.title ?? 'Zenzora update';
        customerScaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text(title)),
        );
      });
      FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => unawaited(_saveToken(token)),
      );
      _initialized = true;
    } catch (error) {
      _initialization = null;
      debugPrint('Zenzora Android push setup unavailable: $error');
    }
  }

  static Future<void> registerForUser() async {
    if (kIsWeb || !Platform.isAndroid) return;
    await initialize();
    if (!_initialized) return;
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    try {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) await _saveToken(token);
    } catch (error) {
      debugPrint('Could not register Zenzora push token: $error');
    }
  }

  static Future<void> _saveToken(String token) async {
    try {
      final client = Supabase.instance.client;
      final user = client.auth.currentUser;
      if (user == null || token.isEmpty) return;
      final prefs = await SharedPreferences.getInstance();
      final key = 'zenzora_fcm_token_${user.id}';
      final previous = prefs.getString(key);
      if (previous != null && previous != token) {
        await client.from('customer_fcm_tokens').delete()
            .eq('user_id', user.id).eq('token', previous);
      }
      await client.from('customer_fcm_tokens').upsert(
        {
          'user_id': user.id,
          'token': token,
          'platform': 'android',
          'updated_at': DateTime.now().toIso8601String(),
        },
        onConflict: 'user_id,token',
      );
      await prefs.setString(key, token);
    } catch (error) {
      debugPrint('Could not save Zenzora push token: $error');
    }
  }
  static Future<void> unregisterForUser() async {
    if (!_initialized || kIsWeb || !Platform.isAndroid) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'zenzora_fcm_token_${user.id}';
      final token = await FirebaseMessaging.instance.getToken() ??
          prefs.getString(key);
      if (token != null) {
        await client.from('customer_fcm_tokens').delete()
            .eq('user_id', user.id).eq('token', token);
      }
      await prefs.remove(key);
    } catch (error) {
      debugPrint('Could not unregister Zenzora push token: $error');
    }
  }
}
