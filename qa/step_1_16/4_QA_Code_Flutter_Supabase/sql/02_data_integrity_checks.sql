-- Data integrity checks. READ-ONLY. NEVER run destructive statements on real tournament data.
-- !! ASSUMED SCHEMA !! Table and column names below are GUESSES (tournaments, teams, players,
-- matches). Rename them to match your real Supabase schema before running. Each query returns
-- ONLY problem rows: an empty result = check passed.

-- 1) Teams whose tournament does not exist
select 'ORPHAN_TEAM' as finding, t.id
from teams t left join tournaments tr on tr.id = t.tournament_id
where tr.id is null;

-- 2) Players whose team does not exist
select 'ORPHAN_PLAYER' as finding, p.id
from players p left join teams t on t.id = p.team_id
where t.id is null;

-- 3) Duplicate team names inside one tournament
select 'DUPLICATE_TEAM_NAME' as finding, tournament_id, lower(name) as name, count(*)
from teams group by tournament_id, lower(name) having count(*) > 1;

-- 4) Duplicate jersey numbers inside one team
select 'DUPLICATE_JERSEY' as finding, team_id, jersey_number, count(*)
from players where jersey_number is not null
group by team_id, jersey_number having count(*) > 1;

-- 5) Approved teams exceeding the tournament team limit
select 'TEAM_LIMIT_EXCEEDED' as finding, tr.id, tr.team_limit, count(*) as approved
from tournaments tr join teams t on t.tournament_id = tr.id and t.status = 'approved'
group by tr.id, tr.team_limit having count(*) > tr.team_limit;

-- 6) Matches where a team plays itself
select 'SELF_MATCH' as finding, id from matches where home_team_id = away_team_id;

-- 7) Duplicate match numbers inside one tournament
select 'DUPLICATE_MATCH_NUMBER' as finding, tournament_id, match_number, count(*)
from matches group by tournament_id, match_number having count(*) > 1;

-- 8) Duplicate fixture (same pair, same round) inside one tournament
select 'DUPLICATE_FIXTURE' as finding, tournament_id, round,
       least(home_team_id, away_team_id) as a, greatest(home_team_id, away_team_id) as b, count(*)
from matches where round is not null
group by tournament_id, round, least(home_team_id, away_team_id), greatest(home_team_id, away_team_id)
having count(*) > 1;

-- 9) Matches whose teams belong to a different tournament
select 'CROSS_TOURNAMENT_TEAM' as finding, m.id
from matches m
join teams h on h.id = m.home_team_id
join teams a on a.id = m.away_team_id
where h.tournament_id <> m.tournament_id or a.tournament_id <> m.tournament_id;

-- 10) Completed matches with missing or negative scores
select 'BAD_COMPLETED_MATCH' as finding, id
from matches
where status = 'completed' and (home_score is null or away_score is null or home_score < 0 or away_score < 0);

-- 11) Champion recorded while the Final is not completed
select 'CHAMPION_WITHOUT_FINAL' as finding, tr.id
from tournaments tr
where tr.champion_team_id is not null
  and not exists (select 1 from matches m where m.tournament_id = tr.id
                  and m.round_name = 'Final' and m.status = 'completed');
