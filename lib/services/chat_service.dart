import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  ChatService._();

  static final _firestore = FirebaseFirestore.instance;
  static final _auth = FirebaseAuth.instance;
  static final _random = Random.secure();

  static String normalizeEmail(String email) {
    return email.trim().toLowerCase();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> conversationsStream() {
    final user = _auth.currentUser!;

    return _firestore
        .collection('conversations')
        .where('memberIds', arrayContains: user.uid)
        .snapshots();
  }

  static Stream<QuerySnapshot<Map<String, dynamic>>> messagesStream(
    String conversationId,
  ) {
    return _firestore
        .collection('conversations')
        .doc(conversationId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  static Future<String> createGroup(String title) async {
    final user = _auth.currentUser!;
    final profile = await _currentUserProfile();
    final conversationRef = _firestore.collection('conversations').doc();
    final inviteCode = await _createUnusedInviteCode();

    final batch = _firestore.batch();
    batch.set(conversationRef, {
      'type': 'group',
      'title': title.trim(),
      'inviteCode': inviteCode,
      'memberIds': [user.uid],
      'memberNames': {user.uid: profile.name},
      'memberImages': {user.uid: null},
      'createdBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'lastMessage': '',
      'lastMessageAt': null,
      'lastMessageSenderId': '',
    });
    batch.set(_firestore.collection('inviteCodes').doc(inviteCode), {
      'conversationId': conversationRef.id,
      'createdBy': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    return conversationRef.id;
  }

  static Future<String> joinConversationByCode(String inviteCode) async {
    final user = _auth.currentUser!;
    final code = inviteCode.trim().toUpperCase();

    if (code.length < 6) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Enter a valid invite code.',
      );
    }

    final inviteSnapshot = await _firestore
        .collection('inviteCodes')
        .doc(code)
        .get();

    if (!inviteSnapshot.exists) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'No conversation was found for that invite code.',
      );
    }

    final conversationId = inviteSnapshot.data()?['conversationId'] as String?;

    if (conversationId == null || conversationId.isEmpty) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'That invite code is not valid anymore.',
      );
    }

    final existing = await conversationsStream().first;
    if (existing.docs.any((doc) => doc.id == conversationId)) {
      return conversationId;
    }
    final profile = await _currentUserProfile();
    await _firestore.collection('conversations').doc(conversationId).update({
      'memberIds': FieldValue.arrayUnion([user.uid]),
      'memberNames.${user.uid}': profile.name,
      'memberImages.${user.uid}': null,
      'joinCodeUsed': code,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    return conversationId;
  }

  static Future<String> startDirectChat(String email) async {
    final user = _auth.currentUser!;
    final targetEmail = normalizeEmail(email);

    if (targetEmail == normalizeEmail(user.email ?? '')) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Use another person\'s email address.',
      );
    }

    final targetSnapshot = await _firestore
        .collection('userEmails')
        .doc(targetEmail)
        .get();

    if (!targetSnapshot.exists) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'No account was found for that email address.',
      );
    }

    final targetData = targetSnapshot.data()!;
    final targetUid = targetData['uid'] as String?;

    if (targetUid == null || targetUid.isEmpty) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'That account cannot be contacted right now.',
      );
    }

    final memberIds = [user.uid, targetUid]..sort();
    final conversationId = 'direct_${memberIds.join('_')}';
    final conversationRef = _firestore
        .collection('conversations')
        .doc(conversationId);
    final profile = await _currentUserProfile();
    await _firestore.runTransaction((transaction) async {
      if ((await transaction.get(conversationRef)).exists) return;
      transaction.set(conversationRef, {
        'type': 'direct',
        'title': '',
        'inviteCode': '',
        'memberIds': memberIds,
        'memberNames': {
          user.uid: profile.name,
          targetUid: targetData['username'] ?? 'Chat member',
        },
        'memberImages': {user.uid: null, targetUid: null},
        'createdBy': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
        'lastMessageAt': null,
        'lastMessageSenderId': '',
      });
    });
    return conversationId;
  }

  static Future<void> sendMessage({
    required String conversationId,
    required String text,
    Uint8List? bytes,
    String? attachmentKind,
  }) async {
    final trimmedText = text.trim();

    if (trimmedText.isEmpty) {
      return;
    }

    if (trimmedText.length > 2000) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        message: 'Messages must be 2000 characters or fewer.',
      );
    }

    final user = _auth.currentUser!;
    final profile = await _currentUserProfile();
    final conversationRef = _firestore
        .collection('conversations')
        .doc(conversationId);
    final messageRef = conversationRef.collection('messages').doc();
    final batch = _firestore.batch();

    batch.set(messageRef, {
      'text': trimmedText,
      'createdAt': FieldValue.serverTimestamp(),
      'userId': user.uid,
      'username': profile.name,
      'userImage': profile.photo,
      if (bytes != null) 'attachmentKind': attachmentKind,
    });
    if (bytes != null) {
      batch.set(messageRef.collection('media').doc('file'), {
        'bytes': Blob(bytes),
      });
    }
    batch.update(conversationRef, {
      'lastMessage': trimmedText,
      'lastMessageAt': FieldValue.serverTimestamp(),
      'lastMessageSenderId': user.uid,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  static Future<String> _createUnusedInviteCode() async {
    for (var attempt = 0; attempt < 10; attempt++) {
      final code = _generateInviteCode();
      final codeDoc = await _firestore
          .collection('inviteCodes')
          .doc(code)
          .get();

      if (!codeDoc.exists) {
        return code;
      }
    }

    throw FirebaseException(
      plugin: 'cloud_firestore',
      message: 'Could not create an invite code. Please try again.',
    );
  }

  static String _generateInviteCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

    return List.generate(
      8,
      (_) => alphabet[_random.nextInt(alphabet.length)],
    ).join();
  }

  static Future<_UserProfile> _currentUserProfile() async {
    final user = _auth.currentUser!;
    final userSnapshot = await _firestore
        .collection('users')
        .doc(user.uid)
        .get();
    final data = userSnapshot.data();

    return _UserProfile(
      name: data?['username'] ?? user.displayName ?? 'Chat member',
      photo: data?['photo'],
    );
  }
}

class _UserProfile {
  const _UserProfile({required this.name, this.photo});

  final String name;
  final String? photo;
}
