"""Builds RPC payloads (same camelCase shape as the Dart FixturePlan.toJson)
from the Python mirror, to exercise the SQL migration against a real Postgres."""
import json, sys
from fixture_mirror import *

def src_json(s, fx):
    if s[0] == 'T': return {'type': 'team', 'teamId': s[1]}
    if s[0] == 'W': return {'type': 'winner_of', 'matchId': f'{fx}-m{s[1]}'}
    if s[0] == 'L': return {'type': 'loser_of', 'matchId': f'{fx}-m{s[1]}'}
    return {'type': 'group_position', 'groupId': f'{fx}-g{s[1]}', 'position': s[2]}

BR = {'ko': 'knockout', 'lb': 'losers', 'gf': 'grand_final', 'reset': 'reset_final', 'none': 'none'}
def stage_of(name):
    if name.startswith('wb_'): return 'winners'
    if name.startswith('lb_'): return 'losers'
    if name in ('grand_final', 'reset_final'): return 'grand_final'
    return 'knockout'

def build(fx, tournament, team_ids, fmt, rounds_py, groups=None, cfg=None, user='u'):
    rounds = []
    for r in rounds_py:
        ms = []
        for m in r['m']:
            def tid(s): return s[1] if s[0] == 'T' else None
            ms.append({'id': f'{fx}-m{m.num}', 'fixtureId': fx, 'roundId': f'{fx}-r{r["n"]}',
                       'matchNumber': m.num, 'teamAId': tid(m.a), 'teamBId': tid(m.b),
                       'teamASource': src_json(m.a, fx), 'teamBSource': src_json(m.b, fx),
                       'winnerNextMatchId': f'{fx}-m{m.wn}' if m.wn else None,
                       'loserNextMatchId': f'{fx}-m{m.ln}' if m.ln else None,
                       'groupId': m.g, 'bracketType': m.br_wire, 'matchOrder': m.order})
        rounds.append({'id': f'{fx}-r{r["n"]}', 'fixtureId': fx, 'name': r['name'], 'roundNumber': r['n'],
                       'stage': r['stage'], 'matches': ms, 'byeTeamIds': r.get('byes', [])})
    total = sum(len(r['matches']) for r in rounds)
    cfg = dict(cfg or {}); cfg['format'] = fmt
    return {'fixture': {'id': fx, 'tournamentId': tournament, 'format': fmt, 'status': 'draft',
                        'totalTeams': len(team_ids), 'totalMatches': total, 'totalRounds': len(rounds),
                        'version': 1, 'configuration': cfg, 'createdBy': user,
                        'createdAt': '2026-11-23T04:00:00.000Z', 'updatedAt': '2026-11-23T04:00:00.000Z'},
            'teams': [{'teamId': t, 'teamName': f'Team {i+1}', 'logoPath': None, 'seed': i+1,
                       'groupId': None, 'position': i} for i, t in enumerate(team_ids)],
            'groups': groups or [], 'rounds': rounds}

def prep(rounds_py, stage_fn, br_fn):
    for r in rounds_py:
        r['stage'] = stage_fn(r)
        for m in r['m']: m.br_wire = br_fn(m)
    return rounds_py

def payload(kind, fx, tournament, team_ids, **kw):
    n = len(team_ids); slots = [('T', t) for t in team_ids]
    if kind == 'knockout':
        r = prep(knockout(slots), lambda r: 'knockout', lambda m: 'knockout')
        return build(fx, tournament, team_ids, 'knockout', r)
    if kind == 'double_elimination':
        r = prep(double_elim(slots, kw.get('reset', False)), lambda r: stage_of(r['name']),
                 lambda m: {'ko': 'winners', 'lb': 'losers', 'gf': 'grand_final', 'reset': 'reset_final'}[m.br])
        return build(fx, tournament, team_ids, 'double_elimination', r, cfg={'enableResetFinal': kw.get('reset', False)})
    cycles = 2 if kw.get('double') else 1
    rr_cfg = {'roundRobin': 'double' if cycles == 2 else 'single'}
    if kind == 'league':
        rounds = []; num = 1
        for i, (pairs, byes) in enumerate(rr(team_ids, cycles)):
            rd = {'n': i+1, 'name': f'matchday_{i+1}', 'm': [], 'stage': 'league', 'byes': byes}
            for j, (h, a) in enumerate(pairs):
                m = M(num, j, 'none'); num += 1; m.a, m.b = ('T', h), ('T', a); m.br_wire = 'none'; rd['m'].append(m)
            rounds.append(rd)
        return build(fx, tournament, team_ids, 'league', rounds, cfg=rr_cfg)
    g, q = kw['groups'], kw.get('q')
    groups = distribute(team_ids, g)
    gj = [{'id': f'{fx}-g{i+1}', 'name': chr(65+i), 'teamIds': grp, 'groupOrder': i+1} for i, grp in enumerate(groups)]
    scheds = [rr(grp, cycles) for grp in groups]; days = max(len(s) for s in scheds)
    rounds = []; num = 1
    for d in range(days):
        rd = {'n': d+1, 'name': f'matchday_{d+1}', 'm': [], 'stage': 'group', 'byes': []}
        o = 0
        for gi, s in enumerate(scheds):
            if d >= len(s): continue
            rd['byes'] += s[d][1]
            for h, a in s[d][0]:
                m = M(num, o, 'none'); num += 1; o += 1; m.a, m.b = ('T', h), ('T', a); m.g = f'{fx}-g{gi+1}'; m.br_wire = 'none'; rd['m'].append(m)
        rounds.append(rd)
    cfg = dict(rr_cfg, groupCount=g)
    fmt = 'group_stage'
    if q:
        fmt = 'group_knockout'; cfg['qualifiersPerGroup'] = q
        ranked = [('GP', gi, p) for p in range(1, q+1) for gi in range(1, g+1)]
        kslots = [ranked[s-1] for s in std_order(len(ranked))]
        kr = prep(knockout(kslots, start_round=len(rounds)+1, start_match=num), lambda r: 'knockout', lambda m: 'knockout')
        rounds += kr
    return build(fx, tournament, team_ids, fmt, rounds, groups=gj, cfg=cfg)

if __name__ == '__main__':
    json.dump(payload(sys.argv[1], 'x', 'y', [f't{i}' for i in range(int(sys.argv[2]))]), sys.stdout)
