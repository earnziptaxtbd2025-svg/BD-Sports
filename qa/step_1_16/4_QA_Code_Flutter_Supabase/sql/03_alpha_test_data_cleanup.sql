-- Removes ONLY clearly labeled test records. ASSUMED schema (rename tables/columns).
-- Safe by default: runs inside a transaction that ROLLS BACK. Review the counts, then change
-- ROLLBACK to COMMIT yourself. Never run against real tournament data; label rule: name starts with '[ALPHA TEST]'.
begin;
select 'tournaments to delete' as what, count(*) from tournaments where name like '[ALPHA TEST]%';
select 'teams to delete' as what, count(*) from teams where tournament_id in (select id from tournaments where name like '[ALPHA TEST]%');
select 'matches to delete' as what, count(*) from matches where tournament_id in (select id from tournaments where name like '[ALPHA TEST]%');
-- delete children first (adjust to your FK/cascade setup)
delete from matches where tournament_id in (select id from tournaments where name like '[ALPHA TEST]%');
delete from players where team_id in (select id from teams where tournament_id in (select id from tournaments where name like '[ALPHA TEST]%'));
delete from teams where tournament_id in (select id from tournaments where name like '[ALPHA TEST]%');
delete from tournaments where name like '[ALPHA TEST]%';
rollback;  -- change to COMMIT only after reviewing the counts above
