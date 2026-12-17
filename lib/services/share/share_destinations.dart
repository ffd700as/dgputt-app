import 'dart:io';
import 'dart:ui';

import 'package:appinio_social_share/appinio_social_share.dart';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Result of attempting to share to a Story destination.
enum StoryShareStatus {
  /// Successfully handed off to the target app.
  shared,

  /// The hand-off didn't complete - the app isn't installed, the platform
  /// isn't supported, or the deep link errored. Callers fall back to the
  /// native OS share sheet in every one of these cases.
  failed,
}

/// Owns the outward share actions: Instagram / Facebook Story deep links
/// (background + card sticker) and the native OS share sheet. Kept separate
/// from UI so any surface can reuse it.
class ShareDestinations {
  const ShareDestinations();

  /// dgputt's Facebook App ID (Meta) - required by the IG/FB Story deep links'
  /// `source_application`.
  static const String _facebookAppId = '508454270511587';

  /// Whether direct Instagram/Facebook Story sharing is supported on this
  /// platform. The underlying `appinio_social_share` package only implements
  /// Android and iOS - every other target (macOS, web, Linux, Windows) must
  /// fall back to the native OS share sheet, so callers should hide the Story
  /// destinations there rather than offering controls that always fail.
  static bool get storySharingSupported {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  /// Save/share the flattened composite via the native OS share sheet - the
  /// escape hatch for Feed, Reels, Messages, Save to Photos, etc.
  Future<void> shareComposite(
    Uint8List pngBytes, {
    Rect? sharePositionOrigin,
    String fileName = 'dgputt_share.png',
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(pngBytes, name: fileName, mimeType: 'image/png'),
        ],
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  /// Save the flattened composite to the device photo library / gallery.
  /// Returns whether the save succeeded (false on permission denial or error).
  Future<bool> saveToGallery(
    Uint8List pngBytes, {
    String album = 'dgputt',
  }) async {
    try {
      // Album-scoped access: writing into a named album needs more than the
      // add-only grant, so check/request with `toAlbum` to match.
      if (!await Gal.hasPermission(toAlbum: true)) {
        if (!await Gal.requestPermission(toAlbum: true)) return false;
      }
      await Gal.putImageBytes(pngBytes, album: album);
      return true;
    } catch (e) {
      debugPrint('[dgputt share] save error: $e');
      return false;
    }
  }

  /// Share to an Instagram Story: [background] as the story background and the
  /// card [sticker] on top, so it stays draggable in Instagram's editor.
  ///
  /// Instagram fits a sticker inside its own sticker area, which is inset from
  /// the story canvas, so the sheet - and the card drawn on it - arrives
  /// scaled down. The card is composed larger to compensate; see
  /// [ShareComposer.stickerFit].
  Future<StoryShareStatus> shareToInstagramStory({
    required Uint8List background,
    required Uint8List sticker,
  }) {
    return _shareStory(
      background: background,
      sticker: sticker,
      share: (social, bg, st) => Platform.isIOS
          ? social.iOS.shareToInstagramStory(
              _facebookAppId,
              backgroundImage: bg,
              stickerImage: st,
            )
          : social.android.shareToInstagramStory(
              _facebookAppId,
              backgroundImage: bg,
              stickerImage: st,
            ),
    );
  }

  /// Share to a Facebook Story as one flattened image, card included.
  ///
  /// Facebook sizes a sticker asset by rules of its own and renders ours far
  /// smaller than it was composed - small enough to be unreadable. A background
  /// asset is placed full-frame exactly as handed over, so the card arrives at
  /// the width it was designed at. The trade is that it can't be dragged or
  /// resized inside Facebook: it's part of the picture, not a sticker on top.
  Future<StoryShareStatus> shareToFacebookStory({
    required Uint8List composite,
  }) {
    return _shareStory(
      background: composite,
      share: (social, bg, st) => Platform.isIOS
          ? social.iOS.shareToFacebookStory(_facebookAppId, backgroundImage: bg)
          : social.android.shareToFacebookStory(
              _facebookAppId,
              backgroundImage: bg,
            ),
    );
  }

  Future<StoryShareStatus> _shareStory({
    required Uint8List background,
    Uint8List? sticker,
    required Future<String> Function(
      AppinioSocialShare social,
      String bgPath,
      String? stickerPath,
    )
    share,
  }) async {
    // Guard unsupported platforms: the deep-link plugin only wires up Android
    // and iOS, so anywhere else we report failure and let the caller fall back
    // to the native OS share sheet instead of invoking a no-op native call.
    if (!storySharingSupported) return StoryShareStatus.failed;
    try {
      final social = AppinioSocialShare();
      final bgPath = await _writeTempPng('dgputt_story_bg', background);
      final stickerPath = sticker == null
          ? null
          : await _writeTempPng('dgputt_story_sticker', sticker);
      // Attempt the deep link directly (no install pre-check, which can be a
      // false negative on Android 11+). appinio returns "SUCCESS" on success,
      // else an error string - fall back to the native sheet on anything else.
      final result = await share(social, bgPath, stickerPath);
      debugPrint('[dgputt share] story result: $result');
      return result.trim().toUpperCase() == 'SUCCESS'
          ? StoryShareStatus.shared
          : StoryShareStatus.failed;
    } catch (e) {
      debugPrint('[dgputt share] story error: $e');
      return StoryShareStatus.failed;
    }
  }

  /// Write [bytes] to the app cache dir - the location the platform
  /// FileProvider (`cache-path`) is configured to serve to Instagram/Facebook.
  ///
  /// The name has to stay unique per share: the receiving app reads the file
  /// after this returns, so reusing one path would risk handing Instagram a
  /// half-rewritten image on the next share. Older ones are swept instead.
  Future<String> _writeTempPng(String prefix, Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    await _sweepOldShareFiles(dir, prefix);
    final file = File(
      '${dir.path}/${prefix}_${DateTime.now().microsecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Delete share images this class wrote more than [_tempFileTtl] ago.
  ///
  /// Only files matching our own `prefix_timestamp.png` naming are touched, and
  /// only once they are old enough that the app they were handed to is long
  /// done reading them. Best-effort: a share must never fail because a stale
  /// file could not be removed.
  Future<void> _sweepOldShareFiles(Directory dir, String prefix) async {
    try {
      final cutoff = DateTime.now().subtract(_tempFileTtl);
      await for (final entity in dir.list()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (!name.startsWith('${prefix}_') || !name.endsWith('.png')) continue;
        if ((await entity.stat()).modified.isBefore(cutoff)) {
          await entity.delete();
        }
      }
    } catch (e) {
      debugPrint('[dgputt share] temp sweep skipped: $e');
    }
  }

  /// How long a written share image is left in the cache before it's swept.
  static const Duration _tempFileTtl = Duration(hours: 1);
}
