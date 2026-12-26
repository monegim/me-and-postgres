SELECT waiting.pid, waiting.application_name AS waiting,
       waiting.wait_event, blocker.pid AS blocker_pid,
       blocker.application_name AS blocker,
       clock_timestamp() - waiting.query_start AS elapsed
FROM pg_stat_activity AS waiting
CROSS JOIN LATERAL unnest(pg_blocking_pids(waiting.pid)) AS blocked_by(pid)
JOIN pg_stat_activity AS blocker ON blocker.pid = blocked_by.pid
WHERE waiting.datname = current_database();
