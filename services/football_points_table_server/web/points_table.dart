// Football Points Table UI. Renders ONLY server-calculated data; it never computes points itself.
// All dynamic text goes through textContent / setAttribute (no innerHTML) to rule out XSS.
//
// Compile with:  dart compile js web/points_table.dart -o web/points-table.js -O2

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:http/http.dart' as http;
import 'package:web/web.dart';

typedef Json = Map<String, dynamic>;

Element _$(String id) => document.getElementById(id)!;

void _setHidden(Element e, bool hidden) {
  if (hidden) {
    e.setAttribute('hidden', '');
  } else {
    e.removeAttribute('hidden');
  }
}

void _clear(Node n) => n.textContent = '';

/// Create an element. `class` and `text` are special props; everything else is an attribute.
Element _el(String tag, [Map<String, String> props = const {}, List<Node?> children = const []]) {
  final node = document.createElement(tag);
  props.forEach((k, v) {
    if (k == 'class') {
      node.className = v;
    } else if (k == 'text') {
      node.textContent = v;
    } else {
      node.setAttribute(k, v);
    }
  });
  for (final c in children) {
    if (c != null) node.append(c);
  }
  return node;
}

void _on(EventTarget target, String type, void Function() handler) {
  target.addEventListener(type, ((Event _) => handler()).toJS);
}

final Map<String, String> _params = Uri.parse(window.location.href).queryParameters;
final String? _tournamentId = _params['tournament'];

class _State {
  Json? data;
  String group = _params['group'] ?? 'all';
}

final _State _state = _State();

/// Only plain http(s) or same-origin image URLs are used; anything else falls back to initials.
String? _safeImageUrl(String? url) {
  if (url == null || url.isEmpty) return null;
  try {
    final u = Uri.parse(window.location.origin).resolve(url);
    return (u.scheme == 'https' || u.scheme == 'http') ? u.toString() : null;
  } catch (_) {
    return null;
  }
}

String _initials(String name) {
  final letters = name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
      .join();
  return letters.isEmpty ? '?' : letters;
}

Element _logo(String? url, String name, String cls) {
  final box = _el('span', {'class': cls, 'aria-hidden': 'true'});
  final safe = _safeImageUrl(url);
  void fallback() {
    _clear(box);
    box.append(document.createTextNode(_initials(name)));
  }

  if (safe != null) {
    final img = _el('img', {
      'src': safe,
      'alt': '',
      'loading': 'lazy',
      'decoding': 'async',
      'referrerpolicy': 'no-referrer',
    });
    _on(img, 'error', fallback);
    box.append(img);
  } else {
    fallback();
  }
  return box;
}

void _showNotice(String message, {bool error = false, bool retry = false}) {
  final n = _$('notice');
  n.className = error ? 'notice error' : 'notice';
  _clear(n);
  n.append(document.createTextNode(message));
  if (retry) {
    final b = _el('button', {'class': 'retry', 'type': 'button', 'text': 'Try again'});
    _on(b, 'click', () => unawaited(_load()));
    n.append(b);
  }
  _setHidden(n, false);
}

void _hideNotice() => _setHidden(_$('notice'), true);

final RegExp _statusClass = RegExp(r'^[a-z_]+$');

void _renderHero(Json data) {
  final t = data['tournament'] as Json;
  final hero = _$('hero');
  final banner = _el('div', {'class': 'hero-banner'});
  final bannerUrl = _safeImageUrl(t['bannerUrl'] as String?);
  if (bannerUrl != null) {
    (banner as HTMLElement)
        .style
        .setProperty('background-image', 'url("${bannerUrl.replaceAll(RegExp(r'["\\]'), '')}")');
  }
  const labels = {'league': 'League', 'group': 'Group Stage', 'group_knockout': 'Group + Knockout'};
  final statusRaw = t['status'] as String;
  final status = _el('span', {
    'class': 'badge status ${_statusClass.hasMatch(statusRaw) ? statusRaw : ''}',
    'text': statusRaw.replaceFirst('_', ' '),
  });
  _clear(hero);
  hero.append(banner);
  hero.append(_el('div', {'class': 'hero-body'}, [
    _logo(t['logoUrl'] as String?, t['name'] as String, 'logo'),
    _el('div', {}, [
      _el('h2', {'text': t['name'] as String}),
      _el('div', {'class': 'badges'}, [
        _el('span', {'class': 'badge sport', 'text': '⚽ Football'}),
        status,
        _el('span', {'class': 'badge format', 'text': labels[t['format']] ?? '${t['format']}'}),
      ]),
    ]),
  ]));
  _setHidden(hero, false);
  document.title = '${t['name']} · Points Table';
}

void _renderFilters(Json data) {
  final bar = _$('filters');
  final tournament = data['tournament'] as Json;
  final groups = (data['groups'] as List).cast<Json>();
  if (tournament['usesGroups'] != true || groups.isEmpty) {
    _setHidden(bar, true);
    _clear(bar);
    return;
  }
  final options = <({String key, String label})>[
    (key: 'all', label: 'All Teams'),
    for (final g in groups) (key: '${g['id']}', label: g['name'] as String),
  ];
  if (!options.any((o) => o.key == _state.group)) _state.group = 'all';
  _clear(bar);
  for (final o in options) {
    final b = _el('button', {
      'class': 'chip',
      'type': 'button',
      'role': 'tab',
      'aria-selected': '${o.key == _state.group}',
      'text': o.label,
    });
    _on(b, 'click', () {
      _state.group = o.key;
      final u = Uri.parse(window.location.href);
      final q = Map<String, String>.from(u.queryParameters);
      if (o.key == 'all') {
        q.remove('group');
      } else {
        q['group'] = o.key;
      }
      window.history.replaceState(null, '', u.replace(queryParameters: q).toString());
      _render();
    });
    bar.append(b);
  }
  _setHidden(bar, false);
}

Element _th(String text, [String cls = '', String title = '']) =>
    _el('th', {'scope': 'col', 'class': cls, if (title.isNotEmpty) 'title': title, 'text': text});

Element _num(num v, [String cls = '']) =>
    _el('td', {'class': '$cls ${v == 0 && cls.isEmpty ? 'zero' : ''}'.trim(), 'text': '$v'});

Element _buildRow(Json r) {
  final position = r['position'] as int;
  final mp = r['mp'] as int;
  final tied = r['tied'] == true;
  final tr = _el('tr', {'class': position <= 3 && mp > 0 ? 'top-$position' : ''});
  final posNum = _el('span', {
    'class': 'pos-num',
    'title': tied ? 'Level on points, goal difference and goals scored' : '',
    'text': '$position',
  });
  if (tied) posNum.append(_el('span', {'class': 'tie', 'text': '='}));

  final teamName = r['teamName'] as String;
  final inner = <Node>[
    _logo(r['logoUrl'] as String?, teamName, 'team-logo'),
    _el('span', {'class': 'team-name', 'text': teamName}),
  ];
  final teamUrl = r['teamUrl'] as String?;
  final safeTeamUrl = (teamUrl != null &&
          ((teamUrl.startsWith('/') && !teamUrl.startsWith('//')) || teamUrl.startsWith('https://')))
      ? teamUrl
      : null;
  final Element teamNode = safeTeamUrl != null
      ? _el('a', {'class': 'row-link', 'href': safeTeamUrl, 'aria-label': '$teamName team details'}, inner)
      : _el('div', {'class': 'team-cell'}, inner);

  final gd = r['gd'] as int;
  final winPct = r['winPct'] as num;
  final gdText = gd > 0 ? '+$gd' : '$gd';
  for (final cell in <Node>[
    _el('td', {'class': 'pos'}, [posNum]),
    _el('td', {'class': 'team'}, [teamNode]),
    _num(mp), _num(r['w'] as int), _num(r['d'] as int), _num(r['l'] as int),
    _el('td', {'class': 'pts', 'text': '${r['points']}'}),
    _num(r['gf'] as int), _num(r['ga'] as int),
    _el('td', {'class': 'gd ${gd > 0 ? 'pos-gd' : gd < 0 ? 'neg-gd' : 'zero'}', 'text': gdText}),
    // spec: MP = 0 -> "0%", otherwise one decimal
    _el('td', {'class': winPct == 0 ? 'zero' : '', 'text': mp == 0 ? '0%' : '${winPct.toStringAsFixed(1)}%'}),
  ]) {
    tr.append(cell);
  }
  return tr;
}

Element _buildTable(List<Json> rows) {
  final head = _el('tr', {}, [
    _th('POS', 'pos', 'Position'), _th('TEAM', 'team'),
    _th('MP', '', 'Matches played'), _th('W', '', 'Wins'), _th('D', '', 'Draws'), _th('L', '', 'Losses'),
    _th('PTS', '', 'Points'), _th('GF', '', 'Goals for'), _th('GA', '', 'Goals against'),
    _th('GD', '', 'Goal difference'), _th('WIN %', '', 'Win percentage'),
  ]);
  final table = _el('table', {'class': 'points'}, [
    _el('thead', {}, [head]),
    _el('tbody', {}, [for (final r in rows) _buildRow(r)]),
  ]);
  return _el('div', {
    'class': 'table-scroll',
    'tabindex': '0',
    'role': 'region',
    'aria-label': 'Standings table, scroll horizontally for more columns',
  }, [table]);
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// e.g. "Nov 25, 2026, 3:06 PM" (medium date + short time, local time zone).
String _formatLocal(String iso) {
  final d = DateTime.parse(iso).toLocal();
  final h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  return '${_months[d.month - 1]} ${d.day}, ${d.year}, $h12:$mm ${d.hour < 12 ? 'AM' : 'PM'}';
}

void _render() {
  final data = _state.data;
  if (data == null) return;
  _renderFilters(data);
  final wrap = _$('tables');
  final tournament = data['tournament'] as Json;
  final usesGroups = tournament['usesGroups'] == true;
  final allTables = (data['tables'] as List).cast<Json>();
  final visible =
      _state.group == 'all' ? allTables : allTables.where((t) => '${t['groupId']}' == _state.group);
  _clear(wrap);
  for (final t in visible) {
    final block = _el('section', {'class': 'group-block'});
    if (usesGroups) {
      block.append(_el('h3', {'class': 'group-title', 'text': (t['groupName'] as String?) ?? 'Unassigned teams'}));
    }
    final rows = (t['rows'] as List).cast<Json>();
    block.append(rows.isNotEmpty
        ? _buildTable(rows)
        : _el('div', {'class': 'empty-state', 'text': 'No teams in this group yet.'}));
    wrap.append(block);
  }

  final summary = data['summary'] as Json;
  if (summary['hasTeams'] != true) {
    _showNotice('No approved teams are registered in this tournament yet.');
  } else if (summary['hasCompletedMatches'] != true) {
    _showNotice('No matches have been completed yet. All teams are shown with zero statistics until results are entered.');
  } else {
    _hideNotice();
  }

  _setHidden(_$('legend'), summary['hasTeams'] != true);
  _$('updated').textContent = 'Updated ${_formatLocal(data['generatedAt'] as String)}';
}

void _showSkeleton() {
  final wrap = _$('tables');
  _clear(wrap);
  wrap.append(_el('div', {'class': 'skeleton', 'aria-label': 'Loading standings'},
      [for (var i = 0; i < 5; i++) _el('span')]));
}

String? _errorMessage(Json? body) {
  final err = body?['error'];
  if (err is Map) {
    final m = err['message'];
    if (m is String) return m;
  }
  return null;
}

final RegExp _idPattern = RegExp(r'^\d{1,12}$');

Future<void> _load() async {
  final id = _tournamentId;
  if (id == null || !_idPattern.hasMatch(id)) {
    _clear(_$('tables'));
    _showNotice('Open this page from a tournament (missing tournament id).', error: true);
    return;
  }
  _hideNotice();
  if (_state.data == null) _showSkeleton();
  try {
    final res = await http.get(
      Uri.parse('/api/tournaments/$id/standings'),
      headers: {'Accept': 'application/json'},
    );
    Json? body;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) body = decoded;
    } catch (_) {
      /* non-JSON error page */
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      _state.data = null;
      _clear(_$('tables'));
      _setHidden(_$('hero'), true);
      final message = res.statusCode == 404
          ? 'This tournament could not be found.'
          : (_errorMessage(body) ?? 'Standings could not be loaded.');
      _showNotice(message, error: true, retry: res.statusCode >= 500);
      return;
    }
    _state.data = body!['data'] as Json;
    _renderHero(_state.data!);
    _render();
  } catch (_) {
    if (_state.data != null) {
      _showNotice('You appear to be offline. Showing the last loaded standings.', error: true, retry: true);
      return;
    }
    _clear(_$('tables'));
    _showNotice('Network problem — standings could not be loaded.', error: true, retry: true);
  }
}

void main() {
  unawaited(_load());
  // Pick up result changes without a manual reload (cheap: 304 when nothing changed).
  Timer.periodic(const Duration(seconds: 30), (_) {
    if (!document.hidden && _state.data != null) unawaited(_load());
  });
  _on(document, 'visibilitychange', () {
    if (!document.hidden && _state.data != null) unawaited(_load());
  });
}
