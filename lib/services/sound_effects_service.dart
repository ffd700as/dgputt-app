import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Short sounds the app plays during a round.
enum SoundEffect {
  /// The whole start countdown in one sound: a beep at 0, 0.8 and 1.6 s
  /// (3, 2, 1) and "Go!" at 2.4 s. One play for the lot, because on iOS
  /// every play makes the phone's main thread do audio work that can stall
  /// the screen.
  countdown('sounds/countdown.wav'),

  /// The buzzer when a time limit runs out.
  timeUp('sounds/time_up.wav');

  const SoundEffect(this.asset);

  /// Path under assets/.
  final String asset;
}

/// Plays [SoundEffect]s. One player per sound, kept for the app's
/// lifetime, so a sound starts right away and can play over another.
///
/// The audio session is set once for the whole app: sounds mix with other
/// audio (music keeps playing) and play with the silent switch on, since
/// a countdown or buzzer nobody hears is no use. Each step that can fail
/// does so on its own and is logged, so one failure doesn't silence the
/// rest.
class SoundEffectsService {
  SoundEffectsService._();

  static final SoundEffectsService instance = SoundEffectsService._();

  /// Each sound's player, or its load in progress; null when it couldn't
  /// load (tried again on the next play).
  final Map<SoundEffect, Future<AudioPlayer?>> _players = {};
  Future<void>? _session;

  Future<void> _ensureSession() => _session ??= () async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
        ).build(),
      );
    } catch (e) {
      debugPrint('[SoundEffects] audio session not set: $e');
    }
  }();

  Future<AudioPlayer?> _playerFor(SoundEffect effect) =>
      _players[effect] ??= _load(effect);

  Future<AudioPlayer?> _load(SoundEffect effect) async {
    final AudioPlayer player = AudioPlayer();
    try {
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setSource(AssetSource(effect.asset));
    } catch (e) {
      debugPrint('[SoundEffects] ${effect.name} not loaded: $e');
      _players.remove(effect);
      unawaited(player.dispose());
      return null;
    }
    await _warmUp(effect, player);
    return player;
  }

  /// Plays a moment of [player] muted, so the slow first-play work (the
  /// phone reading the clip, starting audio output) happens now rather
  /// than on the first real play, which is when the screen is moving.
  Future<void> _warmUp(SoundEffect effect, AudioPlayer player) async {
    try {
      await player.setVolume(0);
      await player.resume();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await player.stop();
    } catch (e) {
      debugPrint('[SoundEffects] ${effect.name} warm-up failed: $e');
    } finally {
      try {
        await player.setVolume(1);
      } catch (_) {}
    }
  }

  /// Loads [effects] ahead of time, so the first play has no delay.
  Future<void> preload(Iterable<SoundEffect> effects) async {
    await _ensureSession();
    for (final SoundEffect e in effects) {
      await _playerFor(e);
    }
  }

  /// Stops [effect] if it is playing.
  Future<void> stop(SoundEffect effect) async {
    final AudioPlayer? player = await _players[effect];
    if (player == null) return;
    try {
      await player.stop();
    } catch (e) {
      debugPrint('[SoundEffects] ${effect.name} did not stop: $e');
    }
  }

  /// Plays [effect] from the start, cutting off its previous play.
  Future<void> play(SoundEffect effect) async {
    await _ensureSession();
    final AudioPlayer? player = await _playerFor(effect);
    if (player == null) return;
    try {
      await player.stop();
      await player.resume();
    } catch (e) {
      debugPrint('[SoundEffects] ${effect.name} did not play: $e');
      // Start over with a fresh player next time.
      _players.remove(effect);
      unawaited(player.dispose());
    }
  }
}
