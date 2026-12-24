import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<Uint8List?> fetchCached(String path) async {
  try {
    final url = Uri.parse(web.document.baseURI).resolve(path).toString();
    final res = await web.window
        .fetch(url.toJS, web.RequestInit(method: 'GET', credentials: 'same-origin'))
        .toDart;
    if (res.status < 200 || res.status >= 300) return null;
    final ct = res.headers.get('content-type') ?? '';
    if (ct.contains('text/html')) return null; // a server that answers every path with the app page
    return (await res.arrayBuffer().toDart).toDart.asUint8List();
  } catch (_) {
    return null;
  }
}
