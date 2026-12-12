import '../features/common.dart';
import '../features/voice.dart';
import 'package:chat_app/services/chat_service.dart';
import 'package:flutter/material.dart';
import 'media_actions.dart';

class NewMessage extends StatefulWidget {
  const NewMessage({super.key, required this.conversationId});

  final String conversationId;

  @override
  State<NewMessage> createState() {
    return _NewMessageState();
  }
}

class _NewMessageState extends State<NewMessage> {
  final _messageController = TextEditingController();
  var _isSending = false;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitMessage() async {
    final enteredMessage = _messageController.text.trim();

    if (enteredMessage.isEmpty || _isSending) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSending = true;
    });

    try {
      await ChatService.sendMessage(
        conversationId: widget.conversationId,
        text: enteredMessage,
      );
      if (mounted && _messageController.text.trim() == enteredMessage) {
        _messageController.clear();
      }
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$error'.replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(18),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            PopupMenuButton<String>(
              tooltip: tr(context, 'Attach file'),
              icon: const Icon(Icons.attach_file),
              onSelected: (kind) =>
                  attachFile(context, widget.conversationId, kind),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'camera',
                  child: Text(tr(context, 'Camera')),
                ),
                PopupMenuItem(
                  value: 'photo',
                  child: Text(tr(context, 'Photo')),
                ),
                PopupMenuItem(
                  value: 'document',
                  child: Text(tr(context, 'Document')),
                ),
              ],
            ),
            IconButton(
              tooltip: tr(context, 'Voice message'),
              icon: const Icon(Icons.mic_none),
              onPressed: () => showDialog(
                context: context,
                builder: (_) => VoiceComposer(widget.conversationId),
              ),
            ),
            Expanded(
              child: TextField(
                controller: _messageController,
                textCapitalization: TextCapitalization.sentences,
                autocorrect: true,
                enableSuggestions: true,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submitMessage(),
                decoration: InputDecoration(hintText: tr(context, 'Message')),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 48,
              height: 48,
              child: IconButton.filled(
                tooltip: tr(context, 'Send'),
                onPressed: _isSending ? null : _submitMessage,
                icon: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_rounded),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
