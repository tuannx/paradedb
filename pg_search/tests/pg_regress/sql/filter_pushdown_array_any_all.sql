-- =====================================================================
-- Issue #7737: Filter pushdown for <value> <op> ANY/ALL(<array column>)
-- =====================================================================
-- Verifies that:
--   1. <value> <range op> ANY(<array>) flips the operator when operands
--      are swapped (e.g. `5 < ANY(ia)` pushes down `ia > 5`, not `ia < 5`).
--   2. <value> <op> ALL(<array>) and <value> <> ANY(<array>) are not
--      pushed down to the index, preserving PostgreSQL semantics on
--      multi-element, empty, and NULL-containing arrays.

CREATE EXTENSION IF NOT EXISTS pg_search CASCADE;
SET max_parallel_workers_per_gather = 0;

CREATE TABLE array_ops_7737 (
    id int PRIMARY KEY,
    ia int[]
);

INSERT INTO array_ops_7737 VALUES
    (1, '{1}'),
    (2, '{5}'),
    (3, '{1,9}'),
    (4, '{5,9}'),
    (5, '{}'),
    (6, '{1,NULL}'),
    (7, '{9,NULL}'),
    (8, NULL);

CREATE INDEX array_ops_7737_idx ON array_ops_7737 USING paradedb (id, ia);

-- =====================================================================
-- Test 1: Range operators with ANY(<array>) flip the operator
-- =====================================================================
EXPLAIN (FORMAT TEXT, COSTS OFF, TIMING OFF)
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 < ANY(ia) ORDER BY id;

SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 < ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 <= ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 > ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 >= ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 = ANY(ia) ORDER BY id;

-- Native Postgres parity for ANY
SET paradedb.enable_custom_scan = off;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 < ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 <= ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 > ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 >= ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 = ANY(ia) ORDER BY id;
SET paradedb.enable_custom_scan = on;

-- =====================================================================
-- Test 2: ALL(<array>) and <> ANY(<array>) must not be pushed down
-- =====================================================================
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 = ALL(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 < ALL(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 <> ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND NOT (5 < ANY(ia)) ORDER BY id;

-- Native Postgres parity for ALL and <> ANY
SET paradedb.enable_custom_scan = off;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 = ALL(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 < ALL(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND 5 <> ANY(ia) ORDER BY id;
SELECT id FROM array_ops_7737 WHERE id @@@ pdb.all() AND NOT (5 < ANY(ia)) ORDER BY id;
SET paradedb.enable_custom_scan = on;

-- Cleanup
DROP TABLE array_ops_7737 CASCADE;
