import '../features/voice.dart';
import '../features/common.dart' show tr;
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:chat_app/services/chat_service.dart';

Future<void> choosePhoto(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser!;
  try {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 144,
      maxHeight: 144,
      imageQuality: 65,
    );
    if (photo == null) return;
    if (await photo.length() > 32768) {
      throw const FormatException('Choose a smaller profile photo.');
    }
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'email': user.email,
      'username': user.displayName ?? 'Chat member',
      'photo': base64Encode(await photo.readAsBytes()),
    }, SetOptions(merge: true));
    if (context.mounted) _notice(context, 'Profile photo updated.');
  } catch (error) {
    if (context.mounted) _notice(context, 'Could not update photo. $error');
  }
}

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(tr(context, message))));
}

Future<void> attachFile(
  BuildContext context,
  String conversation,
  String kind,
) async {
  try {
    XFile? file;
    if (kind == 'photo' || kind == 'camera') {
      file = await ImagePicker().pickImage(
        source: kind == 'camera' ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 75,
      );
    } else {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'txt', 'doc', 'docx', 'xlsx', 'csv', 'pptx'],
      );
      file = selection?.xFiles.single;
    }
    if (file == null) return;
    if (await file.length() > 819200) {
      throw const FormatException('Choose a file under 800 KiB.');
    }
    await ChatService.sendMessage(
      conversationId: conversation,
      text: file.name,
      attachmentKind: kind == 'camera' ? 'photo' : kind,
      bytes: await file.readAsBytes(),
    );
  } catch (error) {
    if (context.mounted) _notice(context, 'Could not send file. $error');
  }
}

class AttachmentTile extends StatelessWidget {
  const AttachmentTile({super.key, required this.message});
  final QueryDocumentSnapshot<Map<String, dynamic>> message;

  @override
  Widget build(BuildContext context) {
    final data = message.data();
    final voice = data['attachmentKind'] == 'voice';
    final photo = data['attachmentKind'] == 'photo';
    final name = data['text'] as String;
    return ListTile(
      leading: Icon(
        voice
            ? Icons.play_circle
            : photo
            ? Icons.image_outlined
            : Icons.description_outlined,
      ),
      title: Text(
        voice
            ? tr(context, 'Voice message')
            : photo
            ? tr(context, 'Photo')
            : name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(data['username'] ?? 'Chat member'),
      trailing: Icon(
        voice
            ? Icons.graphic_eq
            : photo
            ? Icons.visibility_outlined
            : Icons.download_outlined,
      ),
      onTap: () async {
        try {
          final snapshot = await message.reference
              .collection('media')
              .doc('file')
              .get();
          final Uint8List bytes = (snapshot.get('bytes') as Blob).bytes;
          if (!context.mounted) return;
          if (voice) {
            await playVoice(context, bytes);
          } else if (photo) {
            await showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                content: InteractiveViewer(child: Image.memory(bytes)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr(ctx, 'Close')),
                  ),
                ],
              ),
            );
          } else {
            await FilePicker.platform.saveFile(
              fileName: name.split(RegExp(r'[/\\]')).last,
              bytes: bytes,
            );
          }
        } catch (error) {
          if (context.mounted) {
            _notice(context, 'Could not open attachment. $error');
          }
        }
      },
    );
  }
}
