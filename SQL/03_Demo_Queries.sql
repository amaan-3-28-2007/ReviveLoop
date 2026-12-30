-- ReviveLoop demo queries
-- Run one part at a time: select the lines of that part and press F5.

USE ReviveLoop;
GO

-- ===== PART 1: TABLES AND DATA =====

-- 1.1 all 12 tables
SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_TYPE = 'BASE TABLE'
ORDER BY TABLE_NAME;

-- 1.2 how many rows each main table has
SELECT 'USER_ACCOUNT' AS table_name, COUNT(*) AS total_rows FROM USER_ACCOUNT
UNION ALL SELECT 'MATERIAL_LOT', COUNT(*) FROM MATERIAL_LOT
UNION ALL SELECT 'CLAIM', COUNT(*) FROM CLAIM
UNION ALL SELECT 'ESCROW_PAYMENT', COUNT(*) FROM ESCROW_PAYMENT
UNION ALL SELECT 'DELIVERY', COUNT(*) FROM DELIVERY
UNION ALL SELECT 'USER_DOCUMENT', COUNT(*) FROM USER_DOCUMENT;

-- 1.3 look at the data
SELECT * FROM USER_ACCOUNT;
SELECT * FROM MATERIAL_LOT;
SELECT * FROM CLAIM;


-- ===== PART 2: KEYS AND CONSTRAINTS =====

-- 2.1 columns, primary key, foreign keys and checks of one table
EXEC sp_help 'MATERIAL_LOT';
EXEC sp_help 'CLAIM';

-- 2.2 all CHECK constraints in the database
SELECT OBJECT_NAME(parent_object_id) AS table_name, name, definition
FROM sys.check_constraints;

-- 2.3 all foreign keys (which table points to which)
SELECT OBJECT_NAME(parent_object_id) AS from_table, OBJECT_NAME(referenced_object_id) AS to_table, name
FROM sys.foreign_keys;


-- ===== PART 3: CONSTRAINTS STOPPING BAD DATA =====
-- each of these should give an error

-- 3.1 UNIQUE: category Glass already exists
INSERT INTO CATEGORY (category_name, carbon_factor_per_kg) VALUES ('Glass', 1.0);
GO

-- 3.2 CHECK: price cannot be negative
UPDATE MATERIAL_LOT SET unit_price = -5 WHERE lot_id = 1;
GO

-- 3.3 FOREIGN KEY: zone 1 is used by users and lots, so it cannot be deleted
DELETE FROM ZONE WHERE zone_id = 1;
GO


-- ===== PART 4: TRANSACTION THAT COMMITS =====
-- Hamza (user 4) claims 20 units of lot 2

-- 4.1 before
SELECT COUNT(*) AS claims FROM CLAIM;
SELECT COUNT(*) AS payments FROM ESCROW_PAYMENT;
SELECT COUNT(*) AS deliveries FROM DELIVERY;
SELECT title, available_quantity FROM vw_LotDetails WHERE lot_id = 2;

-- 4.2 run the transaction
EXEC sp_ClaimLot 4, 2, 20, 'Card', 'Block 13-D, Gulshan-e-Iqbal';

-- 4.3 after: one new row in each table, and 20 less available
SELECT COUNT(*) AS claims FROM CLAIM;
SELECT COUNT(*) AS payments FROM ESCROW_PAYMENT;
SELECT COUNT(*) AS deliveries FROM DELIVERY;
SELECT title, available_quantity FROM vw_LotDetails WHERE lot_id = 2;
GO


-- ===== PART 5: TRANSACTION THAT ROLLS BACK =====
-- 'Bitcoin' is not an allowed payment method.
-- The claim row gets inserted first, then the payment insert fails,
-- so the whole transaction is rolled back.

-- 5.1 before
SELECT COUNT(*) AS claims FROM CLAIM;
SELECT COUNT(*) AS payments FROM ESCROW_PAYMENT;
SELECT COUNT(*) AS deliveries FROM DELIVERY;
GO

-- 5.2 run it (this gives an error)
EXEC sp_ClaimLot 4, 2, 20, 'Bitcoin', 'Block 13-D, Gulshan-e-Iqbal';
GO

-- 5.3 after: same counts as before, nothing was saved
SELECT COUNT(*) AS claims FROM CLAIM;
SELECT COUNT(*) AS payments FROM ESCROW_PAYMENT;
SELECT COUNT(*) AS deliveries FROM DELIVERY;
GO

-- 5.4 another failure: asking for more than what is available
EXEC sp_ClaimLot 4, 1, 999, 'Card', 'Block 13-D, Gulshan-e-Iqbal';
GO


-- ===== PART 6: ROLES BLOCKED IN THE DATABASE =====
-- each of these should give an error

-- 6.1 a supplier (user 2) tries to verify an account. only admin can.
EXEC sp_VerifyAccount 2, 9, 'Verified', NULL;
GO

-- 6.2 a supplier (user 2) is put as the buyer of a claim. the trigger stops it.
INSERT INTO CLAIM (lot_id, buyer_id, quantity_claimed, unit_price_at_claim) VALUES (1, 2, 1, 100);
GO

-- 6.3 Zainab (user 9) is not verified yet, so she cannot claim
EXEC sp_ClaimLot 9, 1, 2, 'Card', 'Block H, North Nazimabad';
GO


-- ===== PART 7: QUERIES BEHIND THE SCREENS =====

-- 7.1 Browse screen: active wood lots, newest first
SELECT title, category_name, grade_label, zone_name, available_quantity, unit_price
FROM vw_LotDetails
WHERE lot_status = 'Active' AND category_name = 'Reclaimed Wood'
ORDER BY listed_at DESC;

-- 7.2 My Claims screen for Hamza (user 4)
SELECT claim_id, title, quantity_claimed, amount_held, escrow_status, delivery_status
FROM vw_ClaimDetails
WHERE buyer_id = 4;

-- 7.3 Driver screen for Kashif (user 7): deliveries not finished yet
SELECT claim_id, title, pickup_address, dropoff_address, delivery_status
FROM vw_ClaimDetails
WHERE driver_id = 7 AND delivery_status IN ('Scheduled', 'In Transit');

-- 7.4 Admin overview: total money in escrow by status
SELECT escrow_status, COUNT(*) AS payments, SUM(amount_held) AS total_pkr
FROM vw_ClaimDetails
GROUP BY escrow_status;

-- 7.5 carbon saved by each category (only delivered claims)
SELECT category_name, SUM(carbon_offset_kg) AS co2_saved_kg
FROM vw_ClaimDetails
WHERE delivery_status = 'Delivered'
GROUP BY category_name;

-- 7.6 accounts waiting for admin approval
SELECT user_id, full_name, role, created_at
FROM USER_ACCOUNT
WHERE account_status = 'Unverified';
GO
