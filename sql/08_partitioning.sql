-- =====================================================================
-- Zomato DBMS Project — Phase 5: Declarative Table Partitioning
-- File: sql/08_partitioning.sql
-- Description: Declarative RANGE partitioning strategy for orders at scale
-- Database: PostgreSQL 15+
-- Authors: Team T0002
-- =====================================================================

SET search_path TO zomato, public;

-- =====================================================================
-- 1. ARCHITECTURAL JUSTIFICATION FOR PARTITIONING
-- =====================================================================
-- 1. Table Selection:
--    'orders' is by far the highest-volume table in the database (3,000,000 rows,
--    471 MB in the large dataset, projected to reach 60M+ rows and 10GB+ at 100x scale).
-- 2. Strategy: RANGE Partitioning on 'placed_at' (Monthly partitions)
--    - Access Pattern Alignment: >80% of customer app, rider dispatch, and partner
--      queries access only recent orders (e.g., today's orders, this week's earnings,
--      last 30 days bestsellers).
--    - Partition Pruning: Queries filtering by date range scan ONLY the relevant
--      monthly child partitions, completely eliminating I/O on older months.
--    - Zero-Cost Data Lifecycle: Dropping historical data (e.g., orders > 2 years old)
--      becomes an instant O(1) metadata operation via DROP TABLE, avoiding massive
--      VACUUM and WAL overhead associated with DELETE statements.
-- 3. PostgreSQL Primary Key Constraint Rule:
--    PostgreSQL declarative partitioning enforces that UNIQUE / PRIMARY KEY
--    constraints on a partitioned table MUST include the partition key column.
--    Therefore, the primary key must be composite: PRIMARY KEY (order_id, placed_at).
-- =====================================================================

-- Clean up previous partitioned tables if present
DROP TABLE IF EXISTS orders_partitioned CASCADE;

-- ---------------------------------------------------------------------
-- 2. PARTITIONED TABLE DDL
-- ---------------------------------------------------------------------
CREATE TABLE orders_partitioned (
    order_id      BIGINT NOT NULL,
    customer_id   INT NOT NULL REFERENCES customers(customer_id) ON DELETE RESTRICT,
    restaurant_id INT NOT NULL REFERENCES restaurants(restaurant_id) ON DELETE RESTRICT,
    partner_id    INT REFERENCES delivery_partners(partner_id) ON DELETE SET NULL,
    coupon_code   VARCHAR(50) REFERENCES coupons(coupon_code) ON DELETE SET NULL,
    placed_at     TIMESTAMPTZ NOT NULL,
    accepted_at   TIMESTAMPTZ,
    picked_up_at  TIMESTAMPTZ,
    delivered_at  TIMESTAMPTZ,
    distance_km   NUMERIC(5,2) NOT NULL,
    item_total    NUMERIC(10,2) NOT NULL,
    delivery_fee  NUMERIC(10,2) NOT NULL,
    discount      NUMERIC(10,2) NOT NULL DEFAULT 0.00,
    total_amount  NUMERIC(10,2) NOT NULL,
    status        VARCHAR(30) NOT NULL,
    -- Composite Primary Key containing partition key (PostgreSQL requirement)
    PRIMARY KEY (order_id, placed_at),
    CONSTRAINT chk_part_distance CHECK (distance_km >= 0),
    CONSTRAINT chk_part_item_total CHECK (item_total >= 0),
    CONSTRAINT chk_part_delivery_fee CHECK (delivery_fee >= 0),
    CONSTRAINT chk_part_discount CHECK (discount >= 0),
    CONSTRAINT chk_part_total_amount CHECK (total_amount >= 0),
    CONSTRAINT chk_part_status CHECK (status IN (
        'PLACED', 'ACCEPTED', 'PREPARING', 'OUT_FOR_DELIVERY',
        'DELIVERED', 'CANCELLED_BY_CUSTOMER', 'CANCELLED_BY_RESTAURANT'
    )),
    CONSTRAINT chk_part_total_calc CHECK (total_amount = (item_total + delivery_fee - discount))
) PARTITION BY RANGE (placed_at);

-- ---------------------------------------------------------------------
-- 3. MONTHLY CHILD PARTITIONS (2025-01 TO 2026-07 + DEFAULT)
-- ---------------------------------------------------------------------
CREATE TABLE orders_y2025m01 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-01-01 00:00:00+05:30') TO ('2025-02-01 00:00:00+05:30');
CREATE TABLE orders_y2025m02 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-02-01 00:00:00+05:30') TO ('2025-03-01 00:00:00+05:30');
CREATE TABLE orders_y2025m03 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-03-01 00:00:00+05:30') TO ('2025-04-01 00:00:00+05:30');
CREATE TABLE orders_y2025m04 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-04-01 00:00:00+05:30') TO ('2025-05-01 00:00:00+05:30');
CREATE TABLE orders_y2025m05 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-05-01 00:00:00+05:30') TO ('2025-06-01 00:00:00+05:30');
CREATE TABLE orders_y2025m06 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-06-01 00:00:00+05:30') TO ('2025-07-01 00:00:00+05:30');
CREATE TABLE orders_y2025m07 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-07-01 00:00:00+05:30') TO ('2025-08-01 00:00:00+05:30');
CREATE TABLE orders_y2025m08 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-08-01 00:00:00+05:30') TO ('2025-09-01 00:00:00+05:30');
CREATE TABLE orders_y2025m09 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-09-01 00:00:00+05:30') TO ('2025-10-01 00:00:00+05:30');
CREATE TABLE orders_y2025m10 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-10-01 00:00:00+05:30') TO ('2025-11-01 00:00:00+05:30');
CREATE TABLE orders_y2025m11 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-11-01 00:00:00+05:30') TO ('2025-12-01 00:00:00+05:30');
CREATE TABLE orders_y2025m12 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2025-12-01 00:00:00+05:30') TO ('2026-01-01 00:00:00+05:30');

CREATE TABLE orders_y2026m01 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-01-01 00:00:00+05:30') TO ('2026-02-01 00:00:00+05:30');
CREATE TABLE orders_y2026m02 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-02-01 00:00:00+05:30') TO ('2026-03-01 00:00:00+05:30');
CREATE TABLE orders_y2026m03 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-03-01 00:00:00+05:30') TO ('2026-04-01 00:00:00+05:30');
CREATE TABLE orders_y2026m04 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-04-01 00:00:00+05:30') TO ('2026-05-01 00:00:00+05:30');
CREATE TABLE orders_y2026m05 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-05-01 00:00:00+05:30') TO ('2026-06-01 00:00:00+05:30');
CREATE TABLE orders_y2026m06 PARTITION OF orders_partitioned
    FOR VALUES FROM ('2026-06-01 00:00:00+05:30') TO ('2026-07-01 00:00:00+05:30');

-- Default partition catches any orders placed outside predefined ranges
CREATE TABLE orders_default PARTITION OF orders_partitioned DEFAULT;

-- ---------------------------------------------------------------------
-- 4. LOCAL INDEXES ON PARTITIONED TABLE
-- In PostgreSQL 11+, creating an index on the partitioned parent automatically
-- cascades to create local indexes on all current and future child partitions.
-- ---------------------------------------------------------------------
CREATE INDEX idx_part_orders_cust_placed
    ON orders_partitioned (customer_id, placed_at DESC);

CREATE INDEX idx_part_orders_rest_placed
    ON orders_partitioned (restaurant_id, placed_at);

CREATE INDEX idx_part_orders_status_placed
    ON orders_partitioned (status, placed_at);

CREATE INDEX idx_part_orders_partner_status
    ON orders_partitioned (partner_id, status, placed_at)
    INCLUDE (delivery_fee);

-- ---------------------------------------------------------------------
-- 5. DATA MIGRATION FROM UNPARTITIONED ORDERS TABLE
-- ---------------------------------------------------------------------
-- Populate partitioned structure from existing orders table
INSERT INTO orders_partitioned
SELECT * FROM orders;

-- Refresh query planner statistics on partitioned structure
ANALYZE orders_partitioned;

-- ---------------------------------------------------------------------
-- 6. DEMONSTRATION OF PARTITION PRUNING WITH EXPLAIN (ANALYZE, BUFFERS)
-- ---------------------------------------------------------------------
-- Query R07 scenario: Querying May 2026 orders for Restaurant 217.
-- With enable_partition_pruning = on, PostgreSQL scans ONLY 'orders_y2026m05'.
-- All other 18 partitions are completely eliminated at planning time!
-- ---------------------------------------------------------------------
EXPLAIN (ANALYZE, BUFFERS)
SELECT order_id, customer_id, total_amount, placed_at
FROM orders_partitioned
WHERE restaurant_id = 217
  AND placed_at >= '2026-05-01 00:00:00+05:30'
  AND placed_at < '2026-06-01 00:00:00+05:30';

-- Contrast with unpartitioned orders table:
EXPLAIN (ANALYZE, BUFFERS)
SELECT order_id, customer_id, total_amount, placed_at
FROM orders
WHERE restaurant_id = 217
  AND placed_at >= '2026-05-01 00:00:00+05:30'
  AND placed_at < '2026-06-01 00:00:00+05:30';
