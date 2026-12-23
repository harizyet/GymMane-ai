import 'dart:convert';

/// Puts the logged sessions that only exist in [local] into [remote].
///
/// Used when two devices saved at the same time and the server kept the other one's state. Everything
/// else in [remote] wins, so the only thing that gets rescued is finished workouts, which are the one
/// thing that can never be recreated. [added] is how many sessions were rescued.
({String text, int added}) mergeLocalSessions(String remote, String local) {
  final Object? r, l;
  try {
    r = jsonDecode(remote);
    l = jsonDecode(local);
  } catch (_) {
    return (text: remote, added: 0);
  }
  if (r is! Map<String, dynamic> || l is! Map<String, dynamic>) return (text: remote, added: 0);
  final theirs = [...?(r['sessions'] as List?)];
  final mine = (l['sessions'] as List?) ?? const [];
  final known = {for (final s in theirs) _key(s)};
  var added = 0;
  for (final s in mine) {
    if (known.add(_key(s))) {
      theirs.add(s);
      added++;
    }
  }
  if (added == 0) return (text: remote, added: 0);
  theirs.sort((a, b) => _key(a).compareTo(_key(b)));
  r['sessions'] = theirs;
  return (text: jsonEncode(r), added: added);
}

String _key(Object? session) {
  if (session is! Map) return '$session';
  return '${session['d']}|${session['dur']}|${session['r']}';
}
