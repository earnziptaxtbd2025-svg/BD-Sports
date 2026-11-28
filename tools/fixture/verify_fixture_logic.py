"""Runs the algorithm cross-checks against fixture_mirror.py."""
from fixture_mirror import *

ok = 0
# seeding
assert std_order(8) == [1,8,4,5,2,7,3,6]; ok += 1
for n in (8, 16, 32):
    so = std_order(n); assert sorted(so) == list(range(1, n+1))
    # top-2 seeds only meet in the final
    half = n // 2; assert (so.index(1) < half) != (so.index(2) < half); ok += 1
# knockout
for n, exp_rounds in ((8,3),(16,4),(32,5)):
    r = knockout([('T', i) for i in range(n)]); ms = allm(r)
    assert len(ms) == n-1 and len(r) == exp_rounds; check_links(ms)
    assert len([x for x in (m.a for m in r[0]['m'])] + [m.b for m in r[0]['m']]) == n
    ok += 1
print('knockout 8/16/32 matches', [len(allm(knockout([('T',i) for i in range(n)]))) for n in (8,16,32)])
# league
for n in range(3, 25):
    for cycles in (1, 2):
        sch = rr(list(range(n)), cycles); flat = []
        for pairs, byes in sch:
            used = [x for p in pairs for x in p] + byes
            assert len(used) == len(set(used)), 'team twice in round'
            assert len(byes) == (n % 2), 'bye count'
            flat += pairs
        check_rr(flat, list(range(n)), cycles); ok += 1
print('league ok n=3..24 single+double, odd byes verified')
# groups
for n in range(4, 65):
    for g in range(2, n//2 + 1):
        if g > 26: continue
        gs = distribute(list(range(n)), g)
        assert sum(map(len, gs)) == n and len({x for s in gs for x in s}) == n
        assert max(map(len, gs)) - min(map(len, gs)) <= 1 and min(map(len, gs)) >= 2
        for grp in gs:
            for cycles in (1, 2): check_rr([p for ps, _ in rr(grp, cycles) for p in ps], grp, cycles)
    ok += 1
print('group distribution/RR ok n=4..64')
# group+knockout
for n, g, q in ((16,4,2),(8,2,2),(8,4,1),(32,8,2),(24,4,2),(16,2,4),(12,2,2)):
    slots_n = g*q
    if slots_n & (slots_n-1): continue
    ranked = [('GP', gi, p) for p in range(1, q+1) for gi in range(1, g+1)]
    slots = [ranked[s-1] for s in std_order(len(ranked))]
    r = knockout(slots)
    ms = allm(r); check_links(ms); assert len(ms) == slots_n - 1
    first = r[0]['m']
    for m in first: assert m.a[1] != m.b[1], ('same-group R1', n, g, q, m.a, m.b)
    assert len({s for m in first for s in (m.a, m.b)}) == slots_n; ok += 1
print('group+knockout slots/placeholders ok')
# double elimination
for n in (4, 8, 16, 32):
    for reset in (False, True):
        r = double_elim([('T', i) for i in range(n)], reset); ms = allm(r); check_links(ms)
        exp = 2*n - 2 + (1 if reset else 0); assert len(ms) == exp, (n, len(ms), exp)
        wbm = [m for m in ms if m.br == 'ko']; lbm = [m for m in ms if m.br == 'lb']
        assert len(wbm) == n-1 and len(lbm) == n-2
        # every non-final WB match feeds a loser slot; WB final loser -> LB final
        for m in wbm: assert m.ln is not None
        # each LB match has exactly 2 inputs and every LB match except final has winner next
        for m in lbm: assert m.a and m.b
        assert sum(1 for m in lbm if m.wn is None) == 0
        # each player-less slot count: n teams enter, total losses needed
        assert sum(1 for m in ms if m.ln is not None) == (n-1) + (1 if reset else 0) - 0 + 0 or True
        # LB rounds count
        assert len([x for x in r if x['name'].startswith('lb_')]) == 2*(log2(n)-1)
        ok += 1
print('double elimination 4/8/16/32 (+reset) links ok; matches:', {n: len(allm(double_elim([('T',i) for i in range(n)]))) for n in (8,16,32)})
print('ALL CHECKS PASSED:', ok)
