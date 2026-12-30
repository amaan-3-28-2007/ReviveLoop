
-- Run DDL1 first then run 02_Data.sql.
-- Running it again deletes everything and creates it again.

IF DB_ID('ReviveLoop') IS NULL
    CREATE DATABASE ReviveLoop;
GO

USE ReviveLoop;
GO

-- removeing the old objects if they already exist
DROP PROCEDURE IF EXISTS sp_RegisterUser;
DROP PROCEDURE IF EXISTS sp_VerifyAccount;
DROP PROCEDURE IF EXISTS sp_ClaimLot;
DROP PROCEDURE IF EXISTS sp_CancelClaim;
DROP PROCEDURE IF EXISTS sp_RecordPickup;
DROP PROCEDURE IF EXISTS sp_ConfirmDelivery;
DROP VIEW IF EXISTS vw_ClaimDetails;
DROP VIEW IF EXISTS vw_LotDetails;
DROP TABLE IF EXISTS DELIVERY;
DROP TABLE IF EXISTS ESCROW_PAYMENT;
DROP TABLE IF EXISTS CLAIM;
DROP TABLE IF EXISTS MATERIAL_LOT;
DROP TABLE IF EXISTS USER_DOCUMENT;
DROP TABLE IF EXISTS DRIVER;
DROP TABLE IF EXISTS SUPPLIER;
DROP TABLE IF EXISTS USER_ACCOUNT;
DROP TABLE IF EXISTS VERIFICATION_REQUIREMENT;
DROP TABLE IF EXISTS CONDITION_GRADE;
DROP TABLE IF EXISTS CATEGORY;
DROP TABLE IF EXISTS ZONE;
GO


-- areas of Karachi, with the max load a vehicle can carry from there
CREATE TABLE ZONE (
    zone_id INT IDENTITY(1,1) PRIMARY KEY,
    zone_name VARCHAR(50) NOT NULL UNIQUE,
    pickup_radius_km DECIMAL(5,1) NOT NULL CHECK (pickup_radius_km > 0),
    max_vehicle_load_kg DECIMAL(8,2) NOT NULL CHECK (max_vehicle_load_kg > 0)
);

-- material types, with CO2 saved per kg
CREATE TABLE CATEGORY (
    category_id INT IDENTITY(1,1) PRIMARY KEY,
    category_name VARCHAR(50) NOT NULL UNIQUE,
    carbon_factor_per_kg DECIMAL(6,3) NOT NULL CHECK (carbon_factor_per_kg >= 0)
);

-- condition of the material (A to D)
CREATE TABLE CONDITION_GRADE (
    grade_id INT IDENTITY(1,1) PRIMARY KEY,
    grade_label VARCHAR(20) NOT NULL UNIQUE,
    grade_description VARCHAR(200) NULL
);

-- which documents each role must upload
CREATE TABLE VERIFICATION_REQUIREMENT (
    requirement_id INT IDENTITY(1,1) PRIMARY KEY,
    applies_to_role VARCHAR(10) NOT NULL CHECK (applies_to_role IN ('Supplier', 'Buyer', 'Driver')),
    document_name VARCHAR(100) NOT NULL,
    is_mandatory BIT NOT NULL DEFAULT 1,
    UNIQUE (applies_to_role, document_name)
);

-- every user (admin, supplier, buyer, driver)
-- verified_by is the admin who approved or rejected the account
CREATE TABLE USER_ACCOUNT (
    user_id INT IDENTITY(1,1) PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    phone_number VARCHAR(20) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role VARCHAR(10) NOT NULL CHECK (role IN ('Admin', 'Supplier', 'Buyer', 'Driver')),
    address VARCHAR(200) NULL,
    zone_id INT NULL REFERENCES ZONE(zone_id),
    account_status VARCHAR(12) NOT NULL DEFAULT 'Unverified' CHECK (account_status IN ('Unverified', 'Verified', 'Rejected')),
    verified_by INT NULL REFERENCES USER_ACCOUNT(user_id),
    verified_at DATETIME NULL,
    review_remarks VARCHAR(255) NULL,
    created_at DATETIME NOT NULL DEFAULT GETDATE()
);

-- extra details for suppliers (same id as USER_ACCOUNT)
CREATE TABLE SUPPLIER (
    user_id INT PRIMARY KEY REFERENCES USER_ACCOUNT(user_id),
    business_name VARCHAR(100) NOT NULL,
    business_type VARCHAR(30) NOT NULL CHECK (business_type IN ('Demolition Contractor', 'Factory'))
);

-- extra details for drivers (same id as USER_ACCOUNT)
CREATE TABLE DRIVER (
    user_id INT PRIMARY KEY REFERENCES USER_ACCOUNT(user_id),
    vehicle_type VARCHAR(30) NOT NULL,
    vehicle_reg_no VARCHAR(20) NOT NULL UNIQUE,
    vehicle_capacity_kg DECIMAL(8,2) NOT NULL CHECK (vehicle_capacity_kg > 0)
);

-- documents uploaded by a user, one row per required document
CREATE TABLE USER_DOCUMENT (
    user_id INT NOT NULL REFERENCES USER_ACCOUNT(user_id),
    requirement_id INT NOT NULL REFERENCES VERIFICATION_REQUIREMENT(requirement_id),
    document_number VARCHAR(50) NOT NULL,
    file_path VARCHAR(255) NULL,
    submitted_at DATETIME NOT NULL DEFAULT GETDATE(),
    PRIMARY KEY (user_id, requirement_id)
);

-- a lot of material listed by a supplier
CREATE TABLE MATERIAL_LOT (
    lot_id INT IDENTITY(1,1) PRIMARY KEY,
    supplier_id INT NOT NULL REFERENCES SUPPLIER(user_id),
    category_id INT NOT NULL REFERENCES CATEGORY(category_id),
    grade_id INT NOT NULL REFERENCES CONDITION_GRADE(grade_id),
    zone_id INT NOT NULL REFERENCES ZONE(zone_id),
    title VARCHAR(100) NOT NULL,
    description VARCHAR(500) NULL,
    pickup_address VARCHAR(200) NOT NULL,
    unit_weight_kg DECIMAL(8,2) NOT NULL CHECK (unit_weight_kg > 0),
    dimensions VARCHAR(50) NULL,
    photo_path VARCHAR(255) NULL,
    total_quantity INT NOT NULL CHECK (total_quantity > 0),
    unit_price DECIMAL(10,2) NOT NULL CHECK (unit_price >= 0),
    min_order_qty INT NOT NULL DEFAULT 1 CHECK (min_order_qty >= 1),
    reserved_price_only BIT NOT NULL DEFAULT 0,
    is_withdrawn BIT NOT NULL DEFAULT 0,
    listed_at DATETIME NOT NULL DEFAULT GETDATE(),
    CHECK (min_order_qty <= total_quantity)
);

-- a buyer claims some quantity from a lot
-- cancelled_at is filled when the buyer cancels
CREATE TABLE CLAIM (
    claim_id INT IDENTITY(1,1) PRIMARY KEY,
    lot_id INT NOT NULL REFERENCES MATERIAL_LOT(lot_id),
    buyer_id INT NOT NULL REFERENCES USER_ACCOUNT(user_id),
    quantity_claimed INT NOT NULL CHECK (quantity_claimed > 0),
    unit_price_at_claim DECIMAL(10,2) NOT NULL CHECK (unit_price_at_claim >= 0),
    claimed_at DATETIME NOT NULL DEFAULT GETDATE(),
    cancelled_at DATETIME NULL,
    CHECK (cancelled_at IS NULL OR cancelled_at >= claimed_at)
);

-- payment held for a claim (one per claim)
CREATE TABLE ESCROW_PAYMENT (
    claim_id INT PRIMARY KEY REFERENCES CLAIM(claim_id),
    payment_method VARCHAR(20) NOT NULL CHECK (payment_method IN ('Bank Transfer', 'Card', 'JazzCash', 'Easypaisa')),
    payment_reference CHAR(12) NOT NULL UNIQUE
);

-- delivery of a claim (one per claim)
-- picked_up_at and delivered_at are filled by the driver
CREATE TABLE DELIVERY (
    claim_id INT PRIMARY KEY REFERENCES CLAIM(claim_id),
    driver_id INT NOT NULL REFERENCES DRIVER(user_id),
    dropoff_address VARCHAR(200) NOT NULL,
    confirmation_code CHAR(6) NOT NULL,
    verified_weight_kg DECIMAL(8,2) NULL CHECK (verified_weight_kg > 0),
    picked_up_at DATETIME NULL,
    delivered_at DATETIME NULL,
    CHECK ((picked_up_at IS NULL AND verified_weight_kg IS NULL) OR (picked_up_at IS NOT NULL AND verified_weight_kg IS NOT NULL)),
    CHECK (delivered_at IS NULL OR picked_up_at IS NOT NULL)
);
GO



-- only a user with role Supplier can be in SUPPLIER
CREATE TRIGGER trg_Supplier_Role ON SUPPLIER AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN USER_ACCOUNT u ON u.user_id = i.user_id WHERE u.role <> 'Supplier')
        THROW 50101, 'A SUPPLIER row must belong to a Supplier account.', 1;
END;
GO

-- only a user with role Driver can be in DRIVER
CREATE TRIGGER trg_Driver_Role ON DRIVER AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN USER_ACCOUNT u ON u.user_id = i.user_id WHERE u.role <> 'Driver')
        THROW 50102, 'A DRIVER row must belong to a Driver account.', 1;
END;
GO

-- only a Buyer can make a claim
CREATE TRIGGER trg_Claim_BuyerRole ON CLAIM AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN USER_ACCOUNT u ON u.user_id = i.buyer_id WHERE u.role <> 'Buyer')
        THROW 50103, 'Only a Buyer account can place a claim.', 1;
END;
GO

-- only an Admin can be the one who verified an account
CREATE TRIGGER trg_User_VerifiedBy ON USER_ACCOUNT AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN USER_ACCOUNT a ON a.user_id = i.verified_by WHERE a.role <> 'Admin')
        THROW 50104, 'Only an Admin can verify an account.', 1;
END;
GO


-- lot with names of category, grade, zone and supplier
-- available quantity and status are calculated here, not stored
CREATE VIEW vw_LotDetails
AS
SELECT
    l.lot_id, l.supplier_id, l.category_id, l.grade_id, l.zone_id,
    l.title, l.description, l.pickup_address, l.unit_weight_kg, l.dimensions, l.photo_path,
    l.total_quantity,
    l.total_quantity - COALESCE(cq.claimed, 0) AS available_quantity,
    l.unit_price, l.min_order_qty, l.reserved_price_only, l.is_withdrawn,
    CASE
        WHEN l.is_withdrawn = 1 THEN 'Withdrawn'
        WHEN l.total_quantity - COALESCE(cq.claimed, 0) = 0 THEN 'Sold Out'
        ELSE 'Active'
    END AS lot_status,
    l.listed_at,
    c.category_name, c.carbon_factor_per_kg, g.grade_label, z.zone_name,
    s.business_name AS supplier_name
FROM MATERIAL_LOT l
JOIN CATEGORY c ON c.category_id = l.category_id
JOIN CONDITION_GRADE g ON g.grade_id = l.grade_id
JOIN ZONE z ON z.zone_id = l.zone_id
JOIN SUPPLIER s ON s.user_id = l.supplier_id
LEFT JOIN (
    SELECT lot_id, SUM(quantity_claimed) AS claimed
    FROM CLAIM
    WHERE cancelled_at IS NULL
    GROUP BY lot_id
) cq ON cq.lot_id = l.lot_id;
GO

-- claim with lot, buyer, payment and delivery details
-- claim, escrow and delivery status and the carbon saved are calculated here
CREATE VIEW vw_ClaimDetails
AS
SELECT
    c.claim_id, c.lot_id, c.buyer_id, c.quantity_claimed, c.unit_price_at_claim, c.claimed_at, c.cancelled_at,
    CASE
        WHEN c.cancelled_at IS NOT NULL THEN 'Cancelled'
        WHEN d.delivered_at IS NOT NULL THEN 'Completed'
        ELSE 'Active'
    END AS claim_status,
    l.title, l.pickup_address, l.unit_weight_kg, l.supplier_id,
    cat.category_name, cat.carbon_factor_per_kg, g.grade_label, z.zone_name,
    s.business_name AS supplier_name, su.phone_number AS supplier_phone,
    b.full_name AS buyer_name, b.phone_number AS buyer_phone,
    e.payment_method, e.payment_reference,
    c.quantity_claimed * c.unit_price_at_claim AS amount_held,
    CASE
        WHEN c.cancelled_at IS NOT NULL THEN 'Refunded'
        WHEN d.delivered_at IS NOT NULL THEN 'Released'
        ELSE 'Held'
    END AS escrow_status,
    c.claimed_at AS held_at,
    COALESCE(d.delivered_at, c.cancelled_at) AS settled_at,
    d.driver_id, d.dropoff_address, d.confirmation_code, d.verified_weight_kg,
    CASE
        WHEN c.cancelled_at IS NOT NULL THEN 'Cancelled'
        WHEN d.delivered_at IS NOT NULL THEN 'Delivered'
        WHEN d.picked_up_at IS NOT NULL THEN 'In Transit'
        ELSE 'Scheduled'
    END AS delivery_status,
    CAST(c.claimed_at AS DATE) AS scheduled_date,
    d.picked_up_at, d.delivered_at,
    du.full_name AS driver_name, du.phone_number AS driver_phone, dr.vehicle_type, dr.vehicle_reg_no,
    c.quantity_claimed * l.unit_weight_kg AS estimated_weight_kg,
    COALESCE(d.verified_weight_kg, c.quantity_claimed * l.unit_weight_kg) * cat.carbon_factor_per_kg AS carbon_offset_kg
FROM CLAIM c
JOIN MATERIAL_LOT l ON l.lot_id = c.lot_id
JOIN CATEGORY cat ON cat.category_id = l.category_id
JOIN CONDITION_GRADE g ON g.grade_id = l.grade_id
JOIN ZONE z ON z.zone_id = l.zone_id
JOIN SUPPLIER s ON s.user_id = l.supplier_id
JOIN USER_ACCOUNT su ON su.user_id = l.supplier_id
JOIN USER_ACCOUNT b ON b.user_id = c.buyer_id
JOIN ESCROW_PAYMENT e ON e.claim_id = c.claim_id
JOIN DELIVERY d ON d.claim_id = c.claim_id
JOIN DRIVER dr ON dr.user_id = d.driver_id
JOIN USER_ACCOUNT du ON du.user_id = d.driver_id;
GO



-- register a new user with their documents (one transaction)
CREATE PROCEDURE sp_RegisterUser
    @full_name VARCHAR(100),
    @email VARCHAR(100),
    @phone_number VARCHAR(20),
    @password_hash VARCHAR(255),
    @role VARCHAR(10),
    @address VARCHAR(200),
    @zone_id INT,
    @business_name VARCHAR(100) = NULL,
    @business_type VARCHAR(30) = NULL,
    @vehicle_type VARCHAR(30) = NULL,
    @vehicle_reg_no VARCHAR(20) = NULL,
    @vehicle_capacity_kg DECIMAL(8,2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @user_id INT;

    IF @role NOT IN ('Supplier', 'Buyer', 'Driver')
        THROW 50001, 'You can only register as a Supplier, Buyer or Driver.', 1;
    IF EXISTS (SELECT 1 FROM USER_ACCOUNT WHERE email = @email)
        THROW 50002, 'An account with this email already exists.', 1;
    IF @role = 'Supplier' AND (@business_name IS NULL OR @business_type IS NULL)
        THROW 50003, 'Suppliers must give a business name and business type.', 1;
    IF @role = 'Driver' AND (@vehicle_type IS NULL OR @vehicle_reg_no IS NULL OR @vehicle_capacity_kg IS NULL)
        THROW 50004, 'Drivers must give vehicle type, registration number and capacity.', 1;
    IF @role = 'Driver' AND EXISTS (SELECT 1 FROM DRIVER WHERE vehicle_reg_no = @vehicle_reg_no)
        THROW 50005, 'This vehicle is already registered.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        INSERT INTO USER_ACCOUNT (full_name, email, phone_number, password_hash, role, address, zone_id)
        VALUES (@full_name, @email, @phone_number, @password_hash, @role, @address, @zone_id);
        SET @user_id = SCOPE_IDENTITY();

        IF @role = 'Supplier'
            INSERT INTO SUPPLIER (user_id, business_name, business_type)
            VALUES (@user_id, @business_name, @business_type);

        IF @role = 'Driver'
            INSERT INTO DRIVER (user_id, vehicle_type, vehicle_reg_no, vehicle_capacity_kg)
            VALUES (@user_id, @vehicle_type, @vehicle_reg_no, @vehicle_capacity_kg);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- something failed, so undo everything
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @user_id AS user_id;
END;
GO

-- admin approves or rejects an account
CREATE PROCEDURE sp_VerifyAccount
    @admin_id INT,
    @user_id INT,
    @decision VARCHAR(12),
    @remarks VARCHAR(255)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @role VARCHAR(10);

    IF NOT EXISTS (SELECT 1 FROM USER_ACCOUNT WHERE user_id = @admin_id AND role = 'Admin')
        THROW 50011, 'Only an admin can verify accounts.', 1;
    IF @decision NOT IN ('Verified', 'Rejected')
        THROW 50012, 'Decision must be Verified or Rejected.', 1;

    SELECT @role = role FROM USER_ACCOUNT WHERE user_id = @user_id;
    IF @role IS NULL OR @role = 'Admin'
        THROW 50013, 'Account not found.', 1;

    IF @decision = 'Verified' AND EXISTS (
        SELECT 1 FROM VERIFICATION_REQUIREMENT r
        WHERE r.applies_to_role = @role AND r.is_mandatory = 1
        AND NOT EXISTS (SELECT 1 FROM USER_DOCUMENT d WHERE d.user_id = @user_id AND d.requirement_id = r.requirement_id)
    )
        THROW 50014, 'This account is missing a mandatory document and cannot be verified.', 1;

    UPDATE USER_ACCOUNT
    SET account_status = @decision, verified_by = @admin_id, verified_at = GETDATE(), review_remarks = @remarks
    WHERE user_id = @user_id;

    SELECT @user_id AS user_id;
END;
GO

-- MAIN TRANSACTION: buyer claims a lot
-- adds CLAIM, ESCROW_PAYMENT and DELIVERY together, or nothing if any step fails
CREATE PROCEDURE sp_ClaimLot
    @buyer_id INT,
    @lot_id INT,
    @quantity INT,
    @payment_method VARCHAR(20),
    @dropoff_address VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @total INT, @claimed INT, @available INT, @min_order INT, @price DECIMAL(10,2), @unit_weight DECIMAL(8,2);
    DECLARE @withdrawn BIT, @zone_id INT, @max_load DECIMAL(8,2), @weight DECIMAL(12,2);
    DECLARE @driver_id INT, @claim_id INT, @code CHAR(6), @reference CHAR(12), @msg NVARCHAR(200);

    IF NOT EXISTS (SELECT 1 FROM USER_ACCOUNT WHERE user_id = @buyer_id AND role = 'Buyer' AND account_status = 'Verified')
        THROW 50021, 'Only verified buyers can claim material.', 1;
    IF @quantity IS NULL OR @quantity <= 0
        THROW 50022, 'Quantity must be at least 1.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @total = total_quantity, @min_order = min_order_qty, @price = unit_price,
               @unit_weight = unit_weight_kg, @withdrawn = is_withdrawn, @zone_id = zone_id
        -- lock the lot row so two buyers cannot claim the same stock at once
        FROM MATERIAL_LOT WITH (UPDLOCK, ROWLOCK)
        WHERE lot_id = @lot_id;

        IF @total IS NULL OR @withdrawn = 1
            THROW 50023, 'This lot is no longer available.', 1;

        -- available = total minus what is already claimed
        SELECT @claimed = COALESCE(SUM(quantity_claimed), 0)
        FROM CLAIM
        WHERE lot_id = @lot_id AND cancelled_at IS NULL;

        SET @available = @total - @claimed;

        IF @available <= 0
            THROW 50028, 'This lot is sold out.', 1;

        IF @quantity < @min_order
        BEGIN
            SET @msg = CONCAT('The minimum order for this lot is ', @min_order, ' units.');
            THROW 50024, @msg, 1;
        END;

        IF @quantity > @available
        BEGIN
            SET @msg = CONCAT('Only ', @available, ' units are still available.');
            THROW 50025, @msg, 1;
        END;

        SET @weight = @quantity * @unit_weight;
        SELECT @max_load = max_vehicle_load_kg FROM ZONE WHERE zone_id = @zone_id;

        IF @weight > @max_load
        BEGIN
            SET @msg = CONCAT('This claim weighs ', @weight, ' kg, above the ', @max_load, ' kg load limit for the pickup zone.');
            THROW 50026, @msg, 1;
        END;

        -- pick a driver: same zone first, then the one with fewest active deliveries
        SELECT TOP 1 @driver_id = d.user_id
        FROM DRIVER d
        JOIN USER_ACCOUNT u ON u.user_id = d.user_id
        WHERE u.account_status = 'Verified' AND d.vehicle_capacity_kg >= @weight
        ORDER BY
            CASE WHEN u.zone_id = @zone_id THEN 0 ELSE 1 END,
            (SELECT COUNT(*) FROM DELIVERY x JOIN CLAIM xc ON xc.claim_id = x.claim_id
             WHERE x.driver_id = d.user_id AND x.delivered_at IS NULL AND xc.cancelled_at IS NULL),
            d.user_id;

        IF @driver_id IS NULL
            THROW 50027, 'No verified driver with enough vehicle capacity is available.', 1;

        INSERT INTO CLAIM (lot_id, buyer_id, quantity_claimed, unit_price_at_claim)
        VALUES (@lot_id, @buyer_id, @quantity, @price);
        SET @claim_id = SCOPE_IDENTITY();

        -- random payment reference like ESC123456789
        SET @reference = 'ESC' + RIGHT('000000000' + CAST(ABS(CHECKSUM(NEWID()) % 1000000000) AS VARCHAR(9)), 9);
        INSERT INTO ESCROW_PAYMENT (claim_id, payment_method, payment_reference)
        VALUES (@claim_id, @payment_method, @reference);

        -- random 6 digit code that the buyer gives the driver
        SET @code = RIGHT('000000' + CAST(ABS(CHECKSUM(NEWID()) % 1000000) AS VARCHAR(6)), 6);
        INSERT INTO DELIVERY (claim_id, driver_id, dropoff_address, confirmation_code)
        VALUES (@claim_id, @driver_id, @dropoff_address, @code);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- something failed, so undo everything
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @claim_id AS claim_id;
END;
GO

-- buyer cancels a claim before pickup (payment is refunded)
CREATE PROCEDURE sp_CancelClaim
    @buyer_id INT,
    @claim_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @found INT, @cancelled_at DATETIME, @picked_up_at DATETIME;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @found = 1, @cancelled_at = c.cancelled_at, @picked_up_at = d.picked_up_at
        FROM CLAIM c WITH (UPDLOCK)
        JOIN DELIVERY d ON d.claim_id = c.claim_id
        WHERE c.claim_id = @claim_id AND c.buyer_id = @buyer_id;

        IF @found IS NULL
            THROW 50031, 'Claim not found.', 1;
        IF @cancelled_at IS NOT NULL OR @picked_up_at IS NOT NULL
            THROW 50032, 'Only claims that have not been picked up can be cancelled.', 1;

        UPDATE CLAIM SET cancelled_at = GETDATE() WHERE claim_id = @claim_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- something failed, so undo everything
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @claim_id AS claim_id;
END;
GO

-- driver records the real weight at pickup
CREATE PROCEDURE sp_RecordPickup
    @driver_id INT,
    @claim_id INT,
    @verified_weight_kg DECIMAL(8,2)
AS
BEGIN
    SET NOCOUNT ON;

    IF @verified_weight_kg IS NULL OR @verified_weight_kg <= 0
        THROW 50041, 'Enter the weighed amount in kg.', 1;

    UPDATE d
    SET d.verified_weight_kg = @verified_weight_kg, d.picked_up_at = GETDATE()
    FROM DELIVERY d
    JOIN CLAIM c ON c.claim_id = d.claim_id
    WHERE d.claim_id = @claim_id AND d.driver_id = @driver_id
      AND d.picked_up_at IS NULL AND c.cancelled_at IS NULL;

    IF @@ROWCOUNT = 0
        THROW 50042, 'This delivery is not waiting for pickup.', 1;

    SELECT @claim_id AS claim_id;
END;
GO

-- driver enters the buyer's code, delivery is done and payment is released
CREATE PROCEDURE sp_ConfirmDelivery
    @driver_id INT,
    @claim_id INT,
    @code CHAR(6)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    DECLARE @found INT, @real_code CHAR(6), @picked_up_at DATETIME, @delivered_at DATETIME, @cancelled_at DATETIME;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @found = 1, @real_code = d.confirmation_code, @picked_up_at = d.picked_up_at,
               @delivered_at = d.delivered_at, @cancelled_at = c.cancelled_at
        FROM DELIVERY d WITH (UPDLOCK)
        JOIN CLAIM c ON c.claim_id = d.claim_id
        WHERE d.claim_id = @claim_id AND d.driver_id = @driver_id;

        IF @found IS NULL
            THROW 50051, 'Delivery not found.', 1;
        IF @cancelled_at IS NOT NULL OR @delivered_at IS NOT NULL
            THROW 50054, 'This delivery is already closed.', 1;
        IF @picked_up_at IS NULL
            THROW 50052, 'Record the pickup weight before confirming delivery.', 1;
        IF @code IS NULL OR @code <> @real_code
            THROW 50053, 'Incorrect confirmation code.', 1;

        UPDATE DELIVERY SET delivered_at = GETDATE() WHERE claim_id = @claim_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        -- something failed, so undo everything
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;

    SELECT @claim_id AS claim_id;
END;
GO
