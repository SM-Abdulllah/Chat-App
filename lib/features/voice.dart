import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'common.dart';
import '../services/chat_service.dart';

class VoiceComposer extends StatefulWidget {
  const VoiceComposer(this.thread, {super.key});
  final String thread;
  @override
  State<VoiceComposer> createState() => _VoiceState();
}

class _VoiceState extends State<VoiceComposer> {
  final recorder = AudioRecorder();
  final samples = BytesBuilder(copy: false);
  StreamSubscription<Uint8List>? subscription;
  int seconds = 0;
  bool recording = false, busy = false;
  Timer? clock;
  Future<void> start() async {
    setState(() => busy = true);
    try {
      if (!await recorder.hasPermission()) {
        throw StateError('Microphone access is required.');
      }
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      subscription = stream.listen((bytes) {
        if (samples.length + bytes.length <= 768000) samples.add(bytes);
      });
      if (!mounted) return;
      setState(() => recording = true);
      clock = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() => seconds++);
        if (seconds >= 24) {
          clock?.cancel();
          guarded(context, stop);
        }
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> stop() async {
    clock?.cancel();
    await recorder.stop();
    await subscription?.cancel();
    if (mounted) setState(() => recording = false);
  }

  Future<void> send() async {
    setState(() => busy = true);
    try {
      if (recording) await stop();
      final bytes = samples.toBytes();
      if (bytes.isEmpty) throw StateError('Record a voice message first.');
      final wav = Uint8List(44 + bytes.length);
      final header = ByteData.sublistView(wav);
      void tag(int offset, String text) => wav.setAll(offset, text.codeUnits);
      tag(0, 'RIFF');
      header.setUint32(4, 36 + bytes.length, Endian.little);
      tag(8, 'WAVEfmt ');
      header.setUint32(16, 16, Endian.little);
      header.setUint16(20, 1, Endian.little);
      header.setUint16(22, 1, Endian.little);
      header.setUint32(24, 16000, Endian.little);
      header.setUint32(28, 32000, Endian.little);
      header.setUint16(32, 2, Endian.little);
      header.setUint16(34, 16, Endian.little);
      tag(36, 'data');
      header.setUint32(40, bytes.length, Endian.little);
      wav.setAll(44, bytes);
      await ChatService.sendMessage(
        conversationId: widget.thread,
        text: 'Voice message',
        attachmentKind: 'voice',
        bytes: wav,
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    clock?.cancel();
    subscription?.cancel();
    recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => AlertDialog(
    title: Text(tr(c, 'Voice message')),
    content: Text('${seconds}s / 24s'),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(c),
        child: Text(tr(c, 'Cancel')),
      ),
      if (!recording && samples.isEmpty)
        FilledButton.icon(
          onPressed: busy ? null : () => guarded(c, start),
          icon: const Icon(Icons.mic),
          label: Text(tr(c, 'Record')),
        )
      else
        FilledButton.icon(
          onPressed: busy ? null : () => guarded(c, send),
          icon: const Icon(Icons.send),
          label: Text(tr(c, 'Send')),
        ),
    ],
  );
}

Future<void> playVoice(BuildContext c, Uint8List bytes) async {
  final player = AudioPlayer();
  try {
    await player.play(BytesSource(bytes, mimeType: 'audio/wav'));
    if (c.mounted) {
      await showDialog<void>(
        context: c,
        builder: (ctx) => AlertDialog(
          title: Text(tr(ctx, 'Voice message')),
          content: IconButton(
            icon: const Icon(Icons.replay),
            onPressed: () =>
                player.play(BytesSource(bytes, mimeType: 'audio/wav')),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(tr(ctx, 'Close')),
            ),
          ],
        ),
      );
    }
  } finally {
    await player.dispose();
  }
}
