import 'package:flutter/services.dart';

Future<Set<String>>? _bundled;
Set<String>? _loaded;

/// The asset paths if the manifest has loaded already, else null.
/// Lets a widget built after the load show the right content in its first
/// frame instead of waiting for a future.
Set<String>? get loadedAssets => _loaded;

/// Every asset path in the bundle, loaded once.
/// Lets screens skip a request for a screenshot that isn't there.
/// Always completes: an empty set if the manifest can't be loaded.
Future<Set<String>> bundledAssets() => _bundled ??= _load();

Future<Set<String>> _load() async {
  // Awaited, not chained: when the manifest is already cached the bundle
  // returns a SynchronousFuture, whose catchError never completes.
  try {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    return _loaded = manifest.listAssets().toSet();
  } catch (_) {
    return _loaded = <String>{};
  }
}
