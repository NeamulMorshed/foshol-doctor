// Evidence photos (plan §3.2): ~1024 px, EXIF-stripped, in the app's files dir (never
// the cache: Android Go clears it). farmer_app implements it.
abstract interface class EvidencePhotos {
  Future<int> freeBytes();

  // Keeps a stripped copy and deletes the raw camera file; returns the copy's path.
  Future<String> keep(String rawPath);

  // A photo the farmer retook.
  Future<void> discard(String path);
}
