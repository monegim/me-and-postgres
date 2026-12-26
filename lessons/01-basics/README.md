# Lesson 1: PostgreSQL basics

This lesson uses one standalone PostgreSQL 18 server. It is not configured for
replication or automatic failover.

## Start and connect

From the repository root:

```console
just up
just status
just psql
```

At the `psql` prompt, try:

```sql
CREATE TABLE notes (
    id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    body text
);

INSERT INTO notes (body) VALUES ('My first PostgreSQL row');
SELECT * FROM notes;
```

Exit `psql` with `\q`.

## Understand persistence

Stop and remove the container, then start it again:

```console
just down
just up
just psql
```

Run `SELECT * FROM notes;` again. The row remains because Compose stores the
database files in a named volume, separate from the container.

`just down` preserves that volume. To intentionally start over and delete the
database files, run `docker compose down --volumes` from the repository root.
