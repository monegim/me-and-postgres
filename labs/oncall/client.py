"""A local client that survives a PostgreSQL leader crash behind HAProxy."""
import os
import sys
import time
from pathlib import Path

import psycopg

KEY = "checkout-42"
AMOUNT = 750
REQUEST = {"key": KEY, "amount": AMOUNT}
RETRY = Path("/tmp/retry.sql")


def connect(host="proxy"):
    return psycopg.connect(
        host=host, user="postgres", password="postgres", dbname="postgres",
        connect_timeout=2, autocommit=True, application_name="checkout",
    )


def primary():
    deadline = time.monotonic() + 60
    while time.monotonic() < deadline:
        try:
            with connect() as db:
                if db.execute("SELECT NOT pg_is_in_recovery()").fetchone()[0]:
                    return db.execute("SELECT inet_server_addr()").fetchone()[0]
        except psycopg.OperationalError:
            pass
        time.sleep(1)
    raise RuntimeError("No writable endpoint after 60 seconds")


def setup():
    address = primary()
    print(f"Initial writer: {address}", flush=True)
    with connect() as db:
        db.execute("""CREATE TABLE payments (
            id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
            request_key text UNIQUE NOT NULL, cents int NOT NULL
        )""")
    Path("/tmp/initial-writer").write_text(str(address))


def submit():
    # Delay the application's response after COMMIT. The server may have sent
    # a commit response, but the client only returns after the whole batch.
    with connect() as db:
        try:
            db.execute("""BEGIN;
                INSERT INTO payments (request_key, cents) VALUES ('checkout-42',750);
                COMMIT; SELECT pg_sleep(60)""")
        except psycopg.OperationalError:
            print("Connection lost. Outcome unknown to the application.", flush=True)
        else:
            raise RuntimeError("The request completed before the crash")
    address = primary()
    if str(address) == Path("/tmp/initial-writer").read_text():
        raise RuntimeError("The writer did not change")
    print(f"Reconnected through HAProxy to {address}. Pending key: {KEY}", flush=True)


def ready():
    deadline = time.monotonic() + 45
    while time.monotonic() < deadline:
        nodes = {}
        for node in ("node1", "node2"):
            try:
                with connect(node) as db:
                    standby = db.execute("SELECT pg_is_in_recovery()").fetchone()[0]
                    applied = db.execute(
                        "SELECT count(*) FROM payments WHERE request_key=%s", (KEY,)
                    ).fetchone()[0]
                    nodes[standby] = (node, applied)
            except psycopg.Error:
                break
        if len(nodes) == 2 and nodes[True][1] == 1 and nodes[False][1] == 1:
            print(nodes[False][0])
            return
        time.sleep(0.5)
    raise RuntimeError("The standby did not confirm the transaction")


def retry():
    with connect() as db:
        result = db.execute(RETRY.read_text(), REQUEST).fetchall()
        if len(result) != 1 or len(result[0]) != 1:
            raise RuntimeError("Return exactly one payment ID")
        return result[0][0]


def check():
    if not RETRY.is_file():
        raise SystemExit("Create /tmp/retry.sql first.")
    first, second = retry(), retry()
    with connect() as db:
        rows = db.execute("SELECT id, request_key, cents FROM payments").fetchall()
    if first != second or rows != [(first, KEY, AMOUNT)]:
        raise RuntimeError(f"Incorrect retry results: {first}, {second}, {rows}")
    print(f"PASS 105: both retries returned payment {first}; one charge of {AMOUNT} cents")


if __name__ == "__main__":
    commands = {"setup": setup, "submit": submit, "ready": ready, "check": check}
    commands[sys.argv[1]]()
