# Lesson 5 — Prove a backup is recoverable

Run from the root with `just up`. Each run creates a fresh source database
and writes a custom-format logical backup to a private directory under
`/tmp` on your host. The restore creates a separate database in the same
local cluster. Use only archives from this exercise.

1. Run `just backup-lab`. Record the directory and source name. The script
   writes marker 1, takes the backup, then writes marker 2.
2. Predict which markers will survive. Inspect the archive using
   `docker compose exec -T postgres pg_restore --list < /tmp/REPLACE/backup.dump`
   with your directory. Look for the table, data and primary key.
3. Run the printed `just restore-lab` command. Record the target and elapsed
   seconds. The script checks the archive, restores in one transaction
   and compares the recovered rows against the saved snapshot.
4. Confirm marker 1 is present and marker 2 is absent. Record the lost
   write and explain how WAL archiving could narrow that recovery gap.

The timer covers target creation through row verification. A real recovery
time objective also includes detection, provisioning and client cutover.
This drill tests a single database. Cluster roles and point-in-time recovery
need separate exercises.

For a repeatable cleanup, run the exercise in a disposable Compose project
with its own project name. Stop the regular lab before reusing its ports.
The databases persist in that project's volume and the archive stays on
the host until you remove it.

[pg_dump](https://www.postgresql.org/docs/18/app-pgdump.html) ·
[pg_restore](https://www.postgresql.org/docs/18/app-pgrestore.html) ·
[Physical backups with pgBackRest](https://pgbackrest.org/user-guide.html)
