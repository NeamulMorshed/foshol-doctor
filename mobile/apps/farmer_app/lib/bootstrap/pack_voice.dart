import 'package:fd_platform/fd_platform.dart';
import 'package:fd_ui_kit/fd_ui_kit.dart';
import 'package:just_audio/just_audio.dart';

// Plays a line's recorded clip. With no clip, dev and staging let the phone's TTS voice
// speak the text (phase-1b decision P1b-7); prod reports "couldn't sound" instead.
final class PackVoice implements Voice {
  PackVoice({required this.platform, required this.speaksPlaceholders});

  final FdPlatform platform;
  final bool speaksPlaceholders;
  final _player = AudioPlayer();

  @override
  Future<bool> say(SpokenLine line) async {
    final clip = line.audio;
    if (clip != null) {
      try {
        if (clip.scheme == 'asset') {
          await _player.setAsset(clip.path);
        } else {
          await _player.setFilePath(clip.toFilePath());
        }
        await _player.play();
        return true;
      } on Exception {
        return false;
      }
    }
    if (line.placeholder && speaksPlaceholders) {
      return platform.speak(line.text);
    }
    return false;
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    await platform.stopSpeaking();
  }
}
