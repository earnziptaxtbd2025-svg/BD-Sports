"""Applies the Step 1.8 migration twice to a scratch Postgres and exercises the
RPCs and RLS with payloads built by the Python mirror. TEST HARNESS ONLY."""
import json, subprocess, sys, uuid
import make_payloads as mp

SOCK, PORT = sys.argv[1], sys.argv[2]
def psql(sql, user='postgres', role=None, sub=None, check=True):
    pre = ''
    if sub is not None: pre += f"select set_config('request.jwt.claim.sub','{sub}',false) as _x \\gset\n"
    if role: pre += f'set role {role};\n'
    out = subprocess.run(['psql','-h',SOCK,'-p',PORT,'-U',user,'-X','-q','-t','-A','-v','ON_ERROR_STOP=1','-f','-'],
                         input=pre+sql, capture_output=True, text=True)
    if check and out.returncode: raise RuntimeError(out.stderr)
    return out

passed = failed = 0
def ok(name, cond, detail=''):
    global passed, failed
    if cond: passed += 1; print('PASS', name)
    else: failed += 1; print('FAIL', name, detail)

def call(fn, op, payload, sub, role='authenticated'):
    p = json.dumps(payload).replace("'", "''")
    return psql(f"select public.{fn}('{op}', '{p}'::jsonb);", role=role, sub=sub, check=False)

mig = open('../supabase/migrations/20261123000000_step_1_8_fixture_generator.sql').read()
psql(open('supabase_stubs.sql').read())
psql(mig); psql(mig)   # twice: must be re-runnable
ok('migration applies twice without error', True)

ORG, OTHER, SUSP = (str(uuid.uuid4()) for _ in range(3))
psql(f"insert into auth.users values ('{ORG}'),('{OTHER}'),('{SUSP}') on conflict do nothing;"
     f"insert into public.profiles values ('{ORG}',false),('{OTHER}',false),('{SUSP}',true) on conflict do nothing;")
teams = [str(uuid.uuid4()) for _ in range(70)]
psql("insert into public.teams select t, 'Server Name ' || t, null from (select unnest('{%s}'::uuid[]) t) x on conflict do nothing;" % ','.join(teams))

def new_tournament(n_approved, organizer=ORG, extra_status=None):
    t = str(uuid.uuid4())
    psql(f"insert into public.tournaments values ('{t}','{organizer}',false);")
    psql("insert into public.team_registrations select '%s', x, 'approved' from unnest('{%s}'::uuid[]) x;" % (t, ','.join(teams[:n_approved])))
    if extra_status:
        psql(f"insert into public.team_registrations values ('{t}','{teams[69]}','{extra_status}');")
    return t

cases = [('knockout', 8, {}), ('knockout', 16, {}), ('knockout', 32, {}),
         ('league', 7, {'double': True}), ('league', 8, {}),
         ('group_stage', 10, {'groups': 3}), ('group_stage', 16, {'groups': 4, 'double': True}),
         ('group_knockout', 16, {'groups': 4, 'q': 2}), ('group_knockout', 32, {'groups': 8, 'q': 2}),
         ('double_elimination', 8, {}), ('double_elimination', 16, {}), ('double_elimination', 32, {'reset': True})]
for kind, n, kw in cases:
    t = new_tournament(n); fx = str(uuid.uuid4())
    p = mp.payload('group_stage' if kind.startswith('group') else kind, fx, t, teams[:n], **kw)
    r = call('confirm_fixture', uuid.uuid4(), p, ORG)
    good = r.returncode == 0
    ok(f'confirm {kind} n={n} {kw}', good, r.stderr.strip()[:300])
    if good:
        loaded = json.loads(r.stdout.strip().splitlines()[0])
        ok(f'  load shape {kind} n={n}', len(list(m for rd in loaded['rounds'] for m in rd['matches'])) == p['fixture']['totalMatches']
           and loaded['fixture']['status'] == 'confirmed' and loaded['fixture']['version'] == 1 and len(loaded['teams']) == n)

# Idempotency, conflict, replace, versions
T = new_tournament(8); FX1, OP1 = str(uuid.uuid4()), str(uuid.uuid4())
P1 = mp.payload('knockout', FX1, T, teams[:8])
r = call('confirm_fixture', OP1, P1, ORG); ok('first confirm', r.returncode == 0, r.stderr[:200])
r = call('confirm_fixture', OP1, P1, ORG)
ok('retry with same operation id is replayed, not duplicated', r.returncode == 0 and '"replayed": true' in r.stdout, r.stderr[:200])
cnt = psql(f"select count(*) from public.tournament_fixtures where tournament_id='{T}';").stdout.strip()
ok('exactly one fixture row after retry', cnt == '1', cnt)
FX2 = str(uuid.uuid4())
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', FX2, T, teams[:8]), ORG)
ok('second confirm without replace is refused', r.returncode != 0 and 'existing_fixture' in r.stderr, r.stderr[:200])
OP3 = str(uuid.uuid4())
r = call('replace_fixture', OP3, mp.payload('double_elimination', FX2, T, teams[:8]), ORG)
ok('replace creates version 2', r.returncode == 0 and '"version": 2' in r.stdout, r.stderr[:200])
r = call('replace_fixture', OP3, mp.payload('double_elimination', FX2, T, teams[:8]), ORG)
ok('replace retry is idempotent', r.returncode == 0 and '"replayed": true' in r.stdout, r.stderr[:200])
rows = psql(f"select version||':'||status from public.tournament_fixtures where tournament_id='{T}' order by version;").stdout.split()
ok('old version kept as superseded', rows == ['1:superseded', '2:confirmed'], rows)

# Security
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), new_tournament(8), teams[:8]), OTHER)
ok('non-organizer rejected', r.returncode != 0 and 'unauthorized' in r.stderr, r.stderr[:200])
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), new_tournament(8), teams[:8]), SUSP)
ok('suspended user rejected', r.returncode != 0 and 'unauthorized' in r.stderr)
r = psql("select public.confirm_fixture('%s','{}'::jsonb);" % uuid.uuid4(), role='anon', sub='', check=False)
ok('anonymous rejected', r.returncode != 0)
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), str(uuid.uuid4()), teams[:8]), ORG)
ok('unknown tournament rejected', r.returncode != 0 and 'tournament_not_found' in r.stderr, r.stderr[:200])
Tb = new_tournament(7, extra_status='pending')
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), Tb, teams[:7] + [teams[69]]), ORG)
ok('pending team rejected by the server', r.returncode != 0 and 'team_not_approved' in r.stderr, r.stderr[:200])
Tc = new_tournament(8)
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), Tc, teams[8:16]), ORG)
ok('teams from another tournament rejected', r.returncode != 0 and 'team_not_approved' in r.stderr, r.stderr[:200])
Td = new_tournament(8); bad = mp.payload('knockout', str(uuid.uuid4()), Td, teams[:8])
bad['rounds'][0]['matches'][0]['winnerNextMatchId'] = bad['rounds'][0]['matches'][0]['id'].rsplit('-m', 1)[0] + '-m6'
r = call('confirm_fixture', uuid.uuid4(), bad, ORG); ok('broken bracket link rejected', r.returncode != 0 and 'invalidBracketLink' in r.stderr, r.stderr[:200])
bad = mp.payload('knockout', str(uuid.uuid4()), Td, teams[:8]); bad['rounds'][2]['matches'] = []; bad['fixture']['totalMatches'] -= 1
r = call('confirm_fixture', uuid.uuid4(), bad, ORG); ok('wrong match count rejected', r.returncode != 0 and 'invalid_fixture' in r.stderr, r.stderr[:200])
bad = mp.payload('knockout', str(uuid.uuid4()), Td, teams[:8]); bad['teams'][1]['teamId'] = bad['teams'][0]['teamId']
r = call('confirm_fixture', uuid.uuid4(), bad, ORG); ok('duplicate team rejected', r.returncode != 0 and 'duplicateTeam' in r.stderr, r.stderr[:200])
Te = new_tournament(12)
r = call('confirm_fixture', uuid.uuid4(), mp.payload('knockout', str(uuid.uuid4()), Te, teams[:12]), ORG)
ok('unsupported knockout team count rejected', r.returncode != 0 and 'invalid_configuration' in r.stderr, r.stderr[:200])
r = psql("insert into public.tournament_fixtures(id,tournament_id,created_by,format,status,version,total_teams,total_matches,total_rounds) "
         f"values (gen_random_uuid(),'{T}','{ORG}','knockout','confirmed',9,8,7,3);", role='authenticated', sub=ORG, check=False)
ok('direct insert by a client is denied', r.returncode != 0, r.stdout)

# RLS visibility
anon_rows = psql("select count(*) from public.tournament_fixtures;", role='anon', sub='').stdout.strip()
ok('anonymous sees nothing while tournament is unpublished', anon_rows == '0', anon_rows)
psql(f"update public.tournaments set is_published = true where id='{T}';")
anon_rows = psql("select count(*) from public.tournament_fixtures;", role='anon', sub='').stdout.strip()
ok('anonymous sees only the confirmed fixture once published', anon_rows == '1', anon_rows)
anon_ms = psql("select count(*) from public.fixture_matches;", role='anon', sub='').stdout.strip()
ok('anonymous sees matches of the confirmed fixture only', anon_ms == '14', anon_ms)
org_rows = psql("select count(*) from public.tournament_fixtures;", role='authenticated', sub=ORG).stdout.strip()
ok('organizer sees every version of own tournaments', int(org_rows) >= 2)
oth_rows = psql(f"select count(*) from public.tournament_fixtures where tournament_id='{T}';", role='authenticated', sub=OTHER).stdout.strip()
ok('other users see only the confirmed version', oth_rows == '1', oth_rows)
ops = psql("select count(*) from public.fixture_operations;", role='authenticated', sub=ORG).stdout.strip() if False else None
r = psql("select count(*) from public.fixture_operations;", role='authenticated', sub=ORG, check=False)
ok('operations table is not readable by clients', r.returncode != 0 or r.stdout.strip() == '0')
v = psql(f"select public.load_fixture('{T}')->'fixture'->>'version';", role='anon', sub='').stdout.strip()
ok('load_fixture returns the confirmed version', v == '2', v)

# Config validation function (mirrors FixtureRules.checkConfiguration)
def vc(fmt, n, cfg): return json.loads(psql(f"select public.validate_fixture_configuration('{fmt}',{n},'{json.dumps(cfg)}'::jsonb);", role='authenticated', sub=ORG).stdout)
ok('config: knockout 16 ok', vc('knockout', 16, {})['ok'])
ok('config: knockout 12 invalid', vc('knockout', 12, {})['errors'] == ['invalidTeamCount'])
ok('config: league 2 not enough', vc('league', 2, {})['errors'] == ['notEnoughApprovedTeams'])
ok('config: group_knockout 4x2 of 16 ok', vc('group_knockout', 16, {'groupCount': 4, 'qualifiersPerGroup': 2})['ok'])
ok('config: 4x3 slots invalid', vc('group_knockout', 20, {'groupCount': 4, 'qualifiersPerGroup': 3})['errors'] == ['invalidKnockoutSlots'])
ok('config: everyone qualifies invalid', vc('group_knockout', 16, {'groupCount': 4, 'qualifiersPerGroup': 4})['errors'] == ['invalidQualification'])
ok('config: too many groups', vc('group_stage', 8, {'groupCount': 5})['errors'] == ['invalidGroupConfig'])
print(f'\nSQL RESULT: {passed} passed, {failed} failed'); sys.exit(1 if failed else 0)
