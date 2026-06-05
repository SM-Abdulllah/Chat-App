import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

class NotificationService {
  NotificationService._();

  static final _messaging = FirebaseMessaging.instance;
  static StreamSubscription<String>? _tokenRefreshSubscription;

  static Future<void> initializeForCurrentUser() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    try {
      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return;
      }

      final token = await _messaging.getToken();

      if (token != null) {
        await _saveToken(user.uid, token);
      }

      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = _messaging.onTokenRefresh.listen((
        newToken,
      ) async {
        final currentUser = FirebaseAuth.instance.currentUser;

        if (currentUser == null) {
          return;
        }

        await _saveToken(currentUser.uid, newToken);
      });
    } on FirebaseException catch (error) {
      debugPrint('FCM setup failed: ${error.message ?? error.code}');
    }
  }

  static Future<void> removeCurrentUserToken() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return;
    }

    try {
      final token = await _messaging.getToken();

      if (token == null) {
        return;
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('fcmTokens')
          .doc(_tokenDocId(token))
          .delete();
      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = null;
    } on FirebaseException catch (error) {
      debugPrint('FCM token removal failed: ${error.message ?? error.code}');
    }
  }

  static Future<void> _saveToken(String userId, String token) {
    return FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('fcmTokens')
        .doc(_tokenDocId(token))
        .set({
          'token': token,
          'userId': userId,
          'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
          'lastSeenAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  static String _tokenDocId(String token) {
    return base64Url.encode(utf8.encode(token)).replaceAll('=', '');
  }
}
