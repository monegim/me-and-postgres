# Lesson 8 — Configuration drift with Ansible

Use the PostgreSQL 18 target from Lesson 6. Run `just upgrade up` if it is
stopped. Install Ansible on the host. The playbook talks to the target via
Docker Compose and manages the default lock wait for the app database.

1. Run `just automation check` twice. With the default timeout of zero,
   both runs should predict one change. No settings should change.
2. Run `just automation apply`. The playbook sets a two-second timeout and
   checks a new session. Run it again. Expect `changed=0`.
3. Introduce drift in the disposable target.

```sh
docker compose -f lessons/06-upgrade/compose.yaml exec target psql -U postgres -d app -c "ALTER DATABASE app RESET lock_timeout"
```

4. Confirm the dry run detects drift. Apply again and confirm a final dry
   run reports zero changes. Explain why open sessions can retain their
   previous defaults. Compare a lock wait with a slow query.

The reset command above also rolls back the setting for new connections.
Use `just upgrade clean` when you finish to remove both disposable databases.
