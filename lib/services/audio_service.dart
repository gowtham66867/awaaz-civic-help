import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioService shared = AudioService._();
  AudioService._();

  final AudioPlayer _player = AudioPlayer();
  String? _currentSound;
  bool _isPlaying = false;

  static const Map<String, String> _soundAssets = {
    'Rain': 'audio/rain.mp3',
    'Forest': 'audio/forest.mp3',
    'White Noise': 'audio/white_noise.mp3',
    'Binaural Beats': 'audio/binaural.mp3',
    'Silence': '', // no audio
  };

  static const List<String> sounds = [
    'Silence', 'Rain', 'Forest', 'White Noise', 'Binaural Beats',
  ];

  bool get isPlaying => _isPlaying;
  String? get currentSound => _currentSound;

  Future<void> play(String sound) async {
    try {
      await stop();
      _currentSound = sound;
      if (sound == 'Silence') {
        _isPlaying = true;
        return;
      }
      final asset = _soundAssets[sound];
      if (asset == null || asset.isEmpty) return;

      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.play(AssetSource(asset));
      _isPlaying = true;
    } catch (e) {
      debugPrint('AudioService play error: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _player.stop();
      _isPlaying = false;
      _currentSound = null;
    } catch (e) {
      debugPrint('AudioService stop error: $e');
    }
  }

  Future<void> fadeOut({int durationMs = 2000}) async {
    try {
      const steps = 20;
      final stepMs = durationMs ~/ steps;
      for (int i = steps; i >= 0; i--) {
        await _player.setVolume(i / steps);
        await Future.delayed(Duration(milliseconds: stepMs));
      }
      await stop();
    } catch (e) {
      await stop();
    }
  }

  void dispose() {
    _player.dispose();
  }
}
