import 'dart:convert';
import 'package:flutter/material.dart';

// A MessageBubble for showing a single chat message on the ChatScreen.
class MessageBubble extends StatelessWidget {
  // Create a message bubble which is meant to be the first in the sequence.
  const MessageBubble.first({
    super.key,
    required this.userImage,
    required this.username,
    required this.message,
    required this.isMe,
  }) : isFirstInSequence = true;

  // Create a amessage bubble that continues the sequence.
  const MessageBubble.next({
    super.key,
    required this.message,
    required this.isMe,
  }) : isFirstInSequence = false,
       userImage = null,
       username = null;

  // Whether or not this message bubble is the first in a sequence of messages
  // from the same user.
  // Modifies the message bubble slightly for these different cases - only
  // shows user image for the first message from the same user, and changes
  // the shape of the bubble for messages thereafter.
  final bool isFirstInSequence;

  // Image of the user to be displayed next to the bubble.
  // Not required if the message is not the first in a sequence.
  final String? userImage;

  // Username of the user.
  // Not required if the message is not the first in a sequence.
  final String? username;
  final String message;

  // Controls how the MessageBubble will be aligned.
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.sizeOf(context).width;
    final bubbleWidth = screenWidth > 560 ? 380.0 : screenWidth * 0.70;
    final bubbleColor = isMe
        ? theme.colorScheme.primary
        : theme.colorScheme.surface;
    final textColor = isMe
        ? theme.colorScheme.onPrimary
        : const Color(0xFF17202A);
    final accentColor = isMe
        ? theme.colorScheme.secondaryContainer
        : theme.colorScheme.secondary;

    return Padding(
      padding: EdgeInsets.only(top: isFirstInSequence ? 12 : 2, bottom: 2),
      child: Row(
        mainAxisAlignment: isMe
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isMe && isFirstInSequence) _Avatar(userImage: userImage),
          if (!isMe && !isFirstInSequence) const SizedBox(width: 38),
          if (!isMe) const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: isMe
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                if (username != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      username!,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Container(
                  constraints: BoxConstraints(maxWidth: bubbleWidth),
                  padding: const EdgeInsets.symmetric(
                    vertical: 11,
                    horizontal: 14,
                  ),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(
                        !isMe && isFirstInSequence ? 4 : 18,
                      ),
                      topRight: Radius.circular(
                        isMe && isFirstInSequence ? 4 : 18,
                      ),
                      bottomLeft: const Radius.circular(18),
                      bottomRight: const Radius.circular(18),
                    ),
                    border: isMe
                        ? null
                        : Border.all(color: const Color(0xFFE4E9F0)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withAlpha(isMe ? 22 : 12),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Text(
                    message,
                    style: TextStyle(
                      height: 1.35,
                      color: textColor,
                      fontSize: 15,
                    ),
                    softWrap: true,
                  ),
                ),
                if (isFirstInSequence)
                  Container(
                    width: 28,
                    height: 3,
                    margin: const EdgeInsets.only(top: 5),
                    decoration: BoxDecoration(
                      color: accentColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
              ],
            ),
          ),
          if (isMe) const SizedBox(width: 8),
          if (isMe && isFirstInSequence) _Avatar(userImage: userImage),
          if (isMe && !isFirstInSequence) const SizedBox(width: 38),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.userImage});

  final String? userImage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(24),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: CircleAvatar(
        backgroundImage: _image(),
        backgroundColor: theme.colorScheme.primaryContainer,
        child: userImage == null
            ? Icon(Icons.person_rounded, color: theme.colorScheme.primary)
            : null,
      ),
    );
  }

  ImageProvider? _image() {
    final value = userImage;
    if (value == null) return null;
    if (value.startsWith('https://')) return NetworkImage(value);
    try {
      return MemoryImage(base64Decode(value));
    } on FormatException {
      return null;
    }
  }
}
