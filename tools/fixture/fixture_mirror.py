"""Python mirror of the Dart fixture engine algorithms (seeding, knockout,
round-robin, group distribution, group+knockout, double elimination) with an
independent checker. This is NOT the Dart test-suite; it only cross-checks the
algorithm design because the Dart SDK was not available when it was written."""
import itertools, sys

def log2(n):
    r = 0
    while n > 1: n >>= 1; r += 1
    return r

def std_order(n):
    o = [1]
    while len(o) < n:
        size = len(o) * 2
        o = [x for s in o for x in (s, size + 1 - s)]
    return o

class M:
    def __init__(s, num, order, br): s.num, s.order, s.br = num, order, br; s.a = s.b = None; s.wn = s.ln = None; s.g = None

def knockout(slots, start_round=1, start_match=1, prefix=''):
    n = len(slots); rc = log2(n); first = []; nxt = start_match
    for r in range(rc): first.append(nxt); nxt += n >> (r + 1)
    rounds = []
    for r in range(rc):
        rd = {'n': start_round + r, 'm': [], 'name': prefix + {2:'final',4:'semi_final',8:'quarter_final'}.get(n >> r, 'round_of_%d' % (n >> r))}
        for i in range(n >> (r + 1)):
            m = M(first[r] + i, i, 'ko')
            if r == 0: m.a, m.b = slots[2*i], slots[2*i+1]
            else:
                l, rt = rounds[r-1]['m'][2*i], rounds[r-1]['m'][2*i+1]
                m.a, m.b = ('W', l.num), ('W', rt.num); l.wn = rt.wn = m.num
            rd['m'].append(m)
        rounds.append(rd)
    return rounds

def rr(ids, cycles):
    ring = list(ids) + ([None] if len(ids) % 2 else [])
    size = len(ring); first = []; rot = ring[:]
    for r in range(size - 1):
        pairs, byes = [], []
        for i in range(size // 2):
            a, b = rot[i], rot[size-1-i]
            if a is None or b is None:
                t = a if a is not None else b
                if t is not None: byes.append(t)
                continue
            pairs.append((b, a) if (r + i) % 2 else (a, b))
        first.append((pairs, byes)); rot = [rot[0], rot[-1]] + rot[1:size-1]
    if cycles == 1: return first
    return first + [([(y, x) for x, y in p], b) for p, b in first]

def distribute(ids, g):
    base, extra = divmod(len(ids), g); cap = [base + (1 if i < extra else 0) for i in range(g)]
    groups = [[] for _ in range(g)]; cur = 0
    for t in ids:
        while True:
            row, col = divmod(cur, g); idx = col if row % 2 == 0 else g - 1 - col; cur += 1
            if len(groups[idx]) < cap[idx]: groups[idx].append(t); break
    return groups

def check_rr(pairs_list, ids, cycles):
    n = len(ids); assert len(pairs_list) == n*(n-1)//2*cycles, 'rr count'
    un = {}; od = {}
    for a, b in pairs_list:
        un[frozenset((a,b))] = un.get(frozenset((a,b)),0)+1; od[(a,b)] = od.get((a,b),0)+1
    assert len(un) == n*(n-1)//2 and all(c == cycles for c in un.values()), 'rr pairs'
    if cycles == 2: assert all(c == 1 for c in od.values()), 'rr ordered'

def check_links(matches):
    by = {m.num: m for m in matches}
    assert sorted(by) == list(range(1, len(matches)+1)), 'numbering'
    for m in matches:
        for s in (m.a, m.b):
            if s[0] in 'WL':
                f = by[s[1]]; ptr = f.wn if s[0] == 'W' else f.ln
                assert ptr == m.num and f.num < m.num, ('src', m.num, s)
        for ptr, kind in ((m.wn, 'W'), (m.ln, 'L')):
            if ptr is not None:
                t = by[ptr]; assert t.num > m.num
                assert [t.a, t.b].count((kind, m.num)) == 1, ('ptr', m.num, kind)

def double_elim(slots, reset=False):
    n = len(slots); k = log2(n)
    wb = knockout(slots, prefix='wb_'); lc = 2*(k-1)
    def cnt(j): return n >> 2 if j == 1 else (n >> (j//2+1) if j % 2 == 0 else n >> ((j-1)//2+2))
    lb = []; num = n
    for j in range(1, lc+1):
        rd = {'n': k+j, 'm': [], 'name': 'lb_final' if j == lc else 'lb_r%d' % j}
        for i in range(cnt(j)): rd['m'].append(M(num, i, 'lb')); num += 1
        lb.append(rd)
    for j in range(1, lc+1):
        ms = lb[j-1]['m']
        if j == 1:
            d = wb[0]['m']
            for i, m in enumerate(ms):
                m.a = ('L', d[2*i].num); m.b = ('L', d[2*i+1].num); d[2*i].ln = d[2*i+1].ln = m.num
        elif j % 2 == 0:
            t = j // 2; prev = lb[j-2]['m']; d = wb[t]['m']
            for i, m in enumerate(ms):
                dr = d[len(d)-1-i] if t % 2 else d[i]
                m.a = ('W', prev[i].num); m.b = ('L', dr.num); prev[i].wn = m.num; dr.ln = m.num
        else:
            prev = lb[j-2]['m']
            for i, m in enumerate(ms):
                m.a = ('W', prev[2*i].num); m.b = ('W', prev[2*i+1].num); prev[2*i].wn = prev[2*i+1].wn = m.num
    wf = wb[-1]['m'][0]; lf = lb[-1]['m'][0]
    gf = M(num, 0, 'gf'); num += 1; gf.a = ('W', wf.num); gf.b = ('W', lf.num); wf.wn = lf.wn = gf.num
    rounds = wb + lb + [{'n': k+lc+1, 'm': [gf], 'name': 'grand_final'}]
    if reset:
        rs = M(num, 0, 'reset'); rs.a = ('W', gf.num); rs.b = ('L', gf.num); gf.wn = gf.ln = rs.num
        rounds.append({'n': k+lc+2, 'm': [rs], 'name': 'reset_final'})
    return rounds

def allm(rounds): return [m for r in rounds for m in r['m']]

