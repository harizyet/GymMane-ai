import 'package:web/web.dart' as web;

web.HTMLElement? _probe;

double webSafeBottom() {
  try {
    var p = _probe;
    if (p == null) {
      p = web.document.createElement('div') as web.HTMLElement;
      p.style.cssText = 'position:fixed;left:0;bottom:0;width:0;height:0;visibility:hidden;pointer-events:none;'
          'padding-bottom:env(safe-area-inset-bottom,0px);';
      web.document.body!.appendChild(p);
      _probe = p;
    }
    return double.tryParse(web.window.getComputedStyle(p).paddingBottom.replaceAll('px', '')) ?? 0;
  } catch (_) {
    return 0;
  }
}
