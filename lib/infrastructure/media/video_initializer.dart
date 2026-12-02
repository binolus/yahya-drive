import 'package:flutter/foundation.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';

/// Initializes mpv only when a video or audio file is actually going to be
/// played or probed. Loading it during app startup delayed the first frame
/// on Windows for everyone, including people who never open a video.
abstract final class VideoInitializer {
  static bool _ready = false;

  static void ensure() {
    if (_ready) return;
    _ready = true;
    try {
      VideoPlayerMediaKit.ensureInitialized(
        macOS: true,
        windows: true,
        linux: true,
      );
    } catch (e) {
      debugPrint('[Video] Could not initialize mpv: $e');
    }
  }
}
