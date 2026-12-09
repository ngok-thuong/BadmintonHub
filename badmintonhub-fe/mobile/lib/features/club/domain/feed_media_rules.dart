// On-device checks before a photo is uploaded (F09 UC-02 step 2, BR-09-07 / BR-09-09): ≤ 10 photos per post,
// ≤ 10 MB each, JPEG / PNG / HEIC / WebP.
import '../data/feed_models.dart';

/// A file straight from the picker (MIME may be missing on some platforms).
class RawPick {
  const RawPick({required this.name, required this.bytes, this.mime});
  final String name;
  final String? mime;
  final List<int> bytes;
}

enum PickRejection { tooBig, badType, tooMany }

/// Accepted photos (MIME resolved) and the rejected file names with why.
({List<PickedImage> ok, List<(String, PickRejection)> rejected}) checkPicks(List<RawPick> picks, {required int alreadyPicked}) {
  final ok = <PickedImage>[];
  final rejected = <(String, PickRejection)>[];
  for (final p in picks) {
    final mime = imageMimeOf(p.name, p.mime);
    if (mime == null || !feedImageMimes.contains(mime)) {
      rejected.add((p.name, PickRejection.badType));
    } else if (p.bytes.length > feedMaxImageBytes) {
      rejected.add((p.name, PickRejection.tooBig));
    } else if (alreadyPicked + ok.length >= feedMaxImages) {
      rejected.add((p.name, PickRejection.tooMany));
    } else {
      ok.add(PickedImage(name: p.name, mime: mime, bytes: p.bytes));
    }
  }
  return (ok: ok, rejected: rejected);
}
