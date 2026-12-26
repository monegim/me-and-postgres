CREATE ROLE app_user LOGIN PASSWORD 'lab-only';
CREATE TABLE orders (id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY, label text NOT NULL);
INSERT INTO orders (label) SELECT 'batch-' || i FROM generate_series(1,1000) i;
GRANT SELECT, INSERT ON orders TO app_user;
