# Lesson 4 — A migration blocks reads

Use three terminals in the project root. Run `just up` first. The exercise
touches only the local demo table. The reader releases its lock after 60
seconds. The migration waits at most 15 seconds and the read probe waits
at most two seconds.

1. In terminal A, run `just lock-hold`. Note the reader PID.
2. In B, run `just lock-migrate`. In C, immediately run `just lock-check`.
   Record the waiting PID, blocker PID and wait event.
3. In C, run `just lock-read`. Expect a timeout. Why does a new reader
   wait when the original reader holds a compatible lock?
4. After B reports a lock timeout, repeat the read. It should succeed
   while A is still running. If you missed the window, repeat from step 1.
5. After A exits, retry `just lock-migrate` and check `just lock-check`.
   Verify the column with `just psql` followed by `\d dbre_lock_demo`.

## Incident review

The queued schema change requests an exclusive lock. Later readers queue
behind it. Letting the migration time out clears the queue without ending
the original transaction. Record when reads failed, when they recovered,
and how you would bound the next deployment attempt.

[Blocking sessions](https://www.postgresql.org/docs/18/functions-info.html) ·
[Session timeouts](https://www.postgresql.org/docs/18/runtime-config-client.html)
