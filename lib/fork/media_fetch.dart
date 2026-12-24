import 'dart:typed_data';

import 'media_fetch_stub.dart' if (dart.library.js_interop) 'media_fetch_web.dart' as impl;

/// Same-origin GET with the browser's normal HTTP cache (the OwnGym files are immutable and versioned
/// by `?v=`). Returns null on any failure so callers can fall back to GymMane's own artwork.
Future<Uint8List?> fetchCached(String path) => impl.fetchCached(path);
