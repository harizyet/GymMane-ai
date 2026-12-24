import 'dart:convert';
import 'dart:typed_data';

import '../services/server/transport.dart';
import '../services/server/transport_stub.dart' if (dart.library.js_interop) '../services/server/transport_web.dart' as net;
import 'planner_client.dart' show PlannerSend;
import 'scan_models.dart';

class ScanResult {
  ScanResult(this.id, this.transcript, this.programme);
  final String id;
  final String transcript;
  final ScanProgramme programme;
}

class ScanFailure implements Exception {
  ScanFailure(this.kind);
  final String kind; // offline, busy, unavailable, unreadable
}

class ScanClient {
  ScanClient({PlannerSend? send}) : _send = send ?? net.send;
  final PlannerSend _send;

  static const _json = {'content-type': 'application/json'};

  Future<ScanResult> scanImage(Uint8List bytes, {String mime = 'image/jpeg'}) =>
      _call('planner/api/scan', {'image_b64': base64Encode(bytes), 'mime': mime});

  /// Re-reads corrected or pasted text. No model call.
  Future<ScanResult> parseText(String text, {String? scanId}) =>
      _call('planner/api/scan/parse', {'text': text, 'scan_id': ?scanId});

  Future<bool> learnTerm(String abbr, String meaning) async {
    final r = await _send('PUT', 'planner/api/scan/terms',
        body: Uint8List.fromList(utf8.encode(jsonEncode({'abbr': abbr, 'meaning': meaning}))), headers: _json);
    return r.ok;
  }

  Future<ScanResult> _call(String path, Map<String, dynamic> body) async {
    final Reply r = await _send('POST', path, body: Uint8List.fromList(utf8.encode(jsonEncode(body))), headers: _json);
    if (r.status == 0) throw ScanFailure('offline');
    if (r.status == 503) throw ScanFailure('busy');
    if (!r.ok || r.bytes == null) throw ScanFailure('unavailable');
    final j = jsonDecode(utf8.decode(r.bytes!));
    if (j is! Map || j['programme'] is! Map) throw ScanFailure('unreadable');
    final p = ScanProgramme.fromJson(Map<String, dynamic>.from(j['programme'] as Map));
    if (p.sections.isEmpty) throw ScanFailure('unreadable');
    return ScanResult(j['id'] as String? ?? '', j['transcript'] as String? ?? '', p);
  }
}
