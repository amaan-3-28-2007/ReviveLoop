

USE ReviveLoop;
GO

SET DATEFORMAT ymd;

-- zones of Karachi that we cover
INSERT INTO ZONE (zone_name, pickup_radius_km, max_vehicle_load_kg) VALUES
('SITE', 8.0, 5000),
('Korangi', 10.0, 5000),
('Landhi', 10.0, 4000),
('Saddar', 4.0, 1500),
('Clifton', 6.0, 2000),
('Gulshan-e-Iqbal', 7.0, 2500),
('North Nazimabad', 7.0, 2500),
('Malir', 9.0, 3000),
('DHA', 6.0, 2000),
('Orangi', 8.0, 3500);

-- material categories and how much CO2 is saved per kg reused
INSERT INTO CATEGORY (category_name, carbon_factor_per_kg) VALUES
('Reclaimed Wood', 0.870),
('Scrap Metal', 1.800),
('Old Hardware', 1.500),
('Leftover Tiles', 0.650),
('Glass', 0.850),
('Bricks and Stone', 0.240),
('Sanitary Ware', 0.700);

-- condition grades
INSERT INTO CONDITION_GRADE (grade_label, grade_description) VALUES
('A - Like New', 'Clean and ready to use'),
('B - Good', 'Minor marks, usable as is'),
('C - Fair', 'Needs cleaning or light repair'),
('D - Salvage', 'Raw material for heavy rework');

-- documents each role has to upload
INSERT INTO VERIFICATION_REQUIREMENT (applies_to_role, document_name, is_mandatory) VALUES
('Supplier', 'CNIC', 1),
('Supplier', 'NTN Certificate', 1),
('Supplier', 'Business Registration', 0),
('Buyer', 'CNIC', 1),
('Driver', 'CNIC', 1),
('Driver', 'Driving Licence', 1),
('Driver', 'Vehicle Registration Book', 1);

-- the admin account (user 1)
INSERT INTO USER_ACCOUNT (full_name, email, phone_number, password_hash, role, address, zone_id, account_status, created_at) VALUES
('Platform Admin', 'admin@reviveloop.pk', '0300-0000000', 'scrypt:32768:8:1$dz3u56pRwYvEjCsW$a2298e4b1c57d6425b812f7f1e1265bff9d717739d445a5d8ffda2c8dda7b058a7d6cbb38a9bf65c01fa5701a947560c3764e8143601c856d84b3c7740c18f99', 'Admin', NULL, NULL, 'Verified', '2026-10-01 09:00:00');

-- users 2 to 16 (suppliers, buyers and drivers)
-- user 8 and 9 are still waiting for verification, user 14 was rejected
INSERT INTO USER_ACCOUNT (full_name, email, phone_number, password_hash, role, address, zone_id, account_status, verified_by, verified_at, review_remarks, created_at) VALUES
('Imran Qureshi', 'imran@qureshibuilders.pk', '0321-1112233', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Supplier', 'Plot 14, Sector 7, SITE', 1, 'Verified', 1, '2026-10-04 10:00:00', 'Documents checked', '2026-10-03 11:20:00'),
('Sana Malik', 'sana@korangisteel.pk', '0333-4445566', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Supplier', 'Sector 23, Korangi Industrial Area', 2, 'Verified', 1, '2026-10-05 10:00:00', 'Documents checked', '2026-10-04 15:05:00'),
('Hamza Sheikh', 'hamza@woodworks.pk', '0345-7778899', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Block 13-D, Gulshan-e-Iqbal', 6, 'Verified', 1, '2026-10-07 09:30:00', 'CNIC checked', '2026-10-06 10:40:00'),
('Ayesha Raza', 'ayesha@studiorevive.pk', '0312-2223344', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Khayaban-e-Ittehad, Clifton', 5, 'Verified', 1, '2026-10-08 09:30:00', 'CNIC checked', '2026-10-07 13:15:00'),
('Bilal Ahmed', 'bilal@driver.pk', '0300-5556677', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Driver', 'Korangi No. 5', 2, 'Verified', 1, '2026-10-09 10:15:00', 'Licence checked', '2026-10-08 09:30:00'),
('Kashif Ali', 'kashif@driver.pk', '0301-8889900', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Driver', 'Orangi Town, near SITE', 1, 'Verified', 1, '2026-10-09 10:20:00', 'Licence checked', '2026-10-08 16:45:00'),
('Farhan Javed', 'farhan@landhimetals.pk', '0322-1231234', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Supplier', 'Landhi Industrial Area', 3, 'Unverified', NULL, NULL, NULL, '2026-12-10 12:10:00'),
('Zainab Hussain', 'zainab@crafts.pk', '0334-9876543', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Block H, North Nazimabad', 7, 'Unverified', NULL, NULL, NULL, '2026-12-11 18:25:00'),
('Nadia Khan', 'nadia@cliftonsalvage.pk', '0300-2468101', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Supplier', 'Block 4, Clifton', 5, 'Verified', 1, '2026-10-13 11:00:00', 'Documents checked', '2026-10-12 10:00:00'),
('Usman Tariq', 'usman@northglass.pk', '0321-1357913', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Supplier', 'Block L, North Nazimabad', 7, 'Verified', 1, '2026-10-15 09:45:00', 'Documents checked', '2026-10-14 14:35:00'),
('Omar Siddiqui', 'omar@makerspace.pk', '0333-5551212', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Abdullah Haroon Road, Saddar', 4, 'Verified', 1, '2026-10-16 10:30:00', 'CNIC checked', '2026-10-15 11:50:00'),
('Mehwish Iqbal', 'mehwish@upcycle.pk', '0345-6660033', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Sector 8, SITE', 1, 'Verified', 1, '2026-10-17 10:30:00', 'CNIC checked', '2026-10-16 17:20:00'),
('Rabia Noor', 'rabia@homedecor.pk', '0312-7774411', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Buyer', 'Block 2, Gulshan-e-Iqbal', 6, 'Rejected', 1, '2026-12-09 11:15:00', 'CNIC number does not match the uploaded copy', '2026-12-08 13:00:00'),
('Imtiaz Khan', 'imtiaz@driver.pk', '0302-4443322', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Driver', 'Landhi No. 3', 3, 'Verified', 1, '2026-10-19 10:00:00', 'Licence checked', '2026-10-18 09:10:00'),
('Waqas Raza', 'waqas@driver.pk', '0303-9990088', 'scrypt:32768:8:1$cNqgCCvRdWRyg4zF$5905fa8d7bf4007e3dc372b2ab797fd450c66aa351e40019991ef504717a523e95414c36f62a4aaaed38e3e418441b36b6026746ebe92084cbc8b9c12b0cdb22', 'Driver', 'Block 7, Gulshan-e-Iqbal', 6, 'Verified', 1, '2026-10-20 10:00:00', 'Licence checked', '2026-10-19 12:30:00');

-- extra details for suppliers
INSERT INTO SUPPLIER (user_id, business_name, business_type) VALUES
(2, 'Qureshi Builders & Demolition', 'Demolition Contractor'),
(3, 'Korangi Steel Fabricators', 'Factory'),
(8, 'Landhi Metal Works', 'Factory'),
(10, 'Clifton Interiors Salvage', 'Demolition Contractor'),
(11, 'North Glassworks', 'Factory');

-- extra details for drivers
INSERT INTO DRIVER (user_id, vehicle_type, vehicle_reg_no, vehicle_capacity_kg) VALUES
(6, 'Shehzore Truck', 'KHI-4521', 2500),
(7, 'Mazda Truck', 'KHI-7788', 5000),
(15, 'Hino Truck', 'KHI-3390', 4000),
(16, 'Suzuki Pickup', 'KHI-1209', 900);

-- documents uploaded by each user
INSERT INTO USER_DOCUMENT (user_id, requirement_id, document_number, submitted_at) VALUES
(2, 1, '42101-1234567-1', '2026-10-03 11:20:00'),
(2, 2, 'NTN-4455667', '2026-10-03 11:20:00'),
(3, 1, '42201-7654321-2', '2026-10-04 15:05:00'),
(3, 2, 'NTN-9988776', '2026-10-04 15:05:00'),
(3, 3, 'SECP-0045123', '2026-10-04 15:05:00'),
(4, 4, '42301-1111111-3', '2026-10-06 10:40:00'),
(5, 4, '42101-2222222-4', '2026-10-07 13:15:00'),
(6, 5, '42401-3333333-5', '2026-10-08 09:30:00'),
(6, 6, 'DL-558812', '2026-10-08 09:30:00'),
(6, 7, 'RB-KHI-4521', '2026-10-08 09:30:00'),
(7, 5, '42501-4444444-6', '2026-10-08 16:45:00'),
(7, 6, 'DL-771203', '2026-10-08 16:45:00'),
(7, 7, 'RB-KHI-7788', '2026-10-08 16:45:00'),
(8, 1, '42601-5555555-7', '2026-12-10 12:10:00'),
(8, 2, 'NTN-1122334', '2026-12-10 12:10:00'),
(9, 4, '42701-6666666-8', '2026-12-11 18:25:00'),
(10, 1, '42201-2468101-2', '2026-10-12 10:00:00'),
(10, 2, 'NTN-5566778', '2026-10-12 10:00:00'),
(10, 3, 'SECP-0078432', '2026-10-12 10:00:00'),
(11, 1, '42101-1357913-5', '2026-10-14 14:35:00'),
(11, 2, 'NTN-3344556', '2026-10-14 14:35:00'),
(12, 4, '42301-5551212-7', '2026-10-15 11:50:00'),
(13, 4, '42401-6660033-1', '2026-10-16 17:20:00'),
(14, 4, '42101-7774411-9', '2026-12-08 13:00:00'),
(15, 5, '42501-4443322-3', '2026-10-18 09:10:00'),
(15, 6, 'DL-604417', '2026-10-18 09:10:00'),
(15, 7, 'RB-KHI-3390', '2026-10-18 09:10:00'),
(16, 5, '42201-9990088-5', '2026-10-19 12:30:00'),
(16, 6, 'DL-889120', '2026-10-19 12:30:00'),
(16, 7, 'RB-KHI-1209', '2026-10-19 12:30:00');

-- material lots listed by suppliers (lots 1 to 16)
INSERT INTO MATERIAL_LOT (supplier_id, category_id, grade_id, zone_id, title, description, pickup_address, unit_weight_kg, dimensions, total_quantity, unit_price, min_order_qty, reserved_price_only, listed_at) VALUES
(2, 1, 2, 1, 'Teak Door Frames', 'Solid teak frames from a 1970s bungalow demolition in PECHS.', 'Plot 14, Sector 7, SITE', 18.00, '210 x 90 cm', 40, 3500.00, 2, 0, '2026-11-02 10:00:00'),
(2, 1, 3, 1, 'Sheesham Floor Planks', 'Old flooring planks, nails removed, needs sanding.', 'Plot 14, Sector 7, SITE', 4.50, '120 x 15 x 2 cm', 300, 450.00, 20, 0, '2026-11-02 10:30:00'),
(2, 4, 1, 1, 'Spanish Floor Tiles (boxes)', 'Unused leftover boxes, each box covers 1.5 sq m.', 'Plot 14, Sector 7, SITE', 25.00, '60 x 60 cm', 60, 2200.00, 5, 1, '2026-11-03 12:00:00'),
(3, 2, 2, 2, 'Mild Steel Offcut Plates', 'Laser-cut offcuts from fabrication line, assorted sizes.', 'Sector 23, Korangi Industrial Area', 12.00, 'Assorted', 150, 1100.00, 10, 0, '2026-11-04 09:00:00'),
(3, 3, 2, 2, 'Brass Door Handles', 'Salvaged brass handles, polished, sets of two.', 'Sector 23, Korangi Industrial Area', 0.80, '15 cm', 200, 650.00, 10, 0, '2026-11-04 09:40:00'),
(3, 2, 4, 2, 'Rebar Bundles', 'Bent rebar from site clearance, good for art and frames.', 'Sector 23, Korangi Industrial Area', 30.00, '6 m bundles', 50, 2400.00, 2, 0, '2026-11-05 14:00:00'),
(2, 5, 2, 1, 'Frosted Window Panes', 'Frosted glass panes removed intact.', 'Plot 14, Sector 7, SITE', 9.00, '90 x 60 cm', 35, 1300.00, 3, 0, '2026-11-06 11:00:00'),
(2, 6, 3, 1, 'Red Bricks (Old Kiln)', 'Old fired bricks cleaned of mortar.', 'Plot 14, Sector 7, SITE', 2.80, '23 x 11 x 7 cm', 1000, 25.00, 100, 0, '2026-11-06 11:30:00'),
(10, 6, 2, 5, 'Marble Floor Offcuts', 'White marble offcuts from a Clifton apartment refit.', 'Block 4, Clifton', 15.00, '60 x 40 cm', 80, 900.00, 5, 0, '2026-11-08 10:00:00'),
(10, 1, 3, 5, 'Wooden Window Shutters', 'Louvred pine shutters, paint peeling, frames sound.', 'Block 4, Clifton', 12.00, '120 x 45 cm', 24, 1800.00, 2, 0, '2026-11-08 10:20:00'),
(10, 7, 2, 5, 'Ceramic Wash Basins', 'Wall-hung basins removed from a hotel renovation.', 'Block 4, Clifton', 14.00, '55 x 45 cm', 18, 2500.00, 1, 1, '2026-11-09 15:00:00'),
(10, 2, 3, 5, 'Copper Cable Offcuts', 'Stripped copper cable ends, sold by the coil.', 'Block 4, Clifton', 1.50, 'Coils', 120, 950.00, 10, 0, '2026-11-10 09:30:00'),
(11, 5, 1, 7, 'Clear Glass Sheets', 'Factory offcut sheets, edges seamed.', 'Block L, North Nazimabad', 11.00, '120 x 90 cm', 40, 1600.00, 4, 0, '2026-11-11 13:00:00'),
(11, 5, 2, 7, 'Glass Bottles (crates)', 'Washed clear bottles, 24 per crate.', 'Block L, North Nazimabad', 18.00, 'Crate of 24', 60, 300.00, 5, 0, '2026-11-11 13:30:00'),
(11, 3, 2, 7, 'Aluminium Window Frames', 'Sliding window frames, glass removed.', 'Block L, North Nazimabad', 6.00, '150 x 120 cm', 30, 1400.00, 2, 0, '2026-11-12 16:00:00'),
(3, 2, 3, 2, 'Steel I-Beams', 'Structural I-beams from a warehouse teardown.', 'Sector 23, Korangi Industrial Area', 45.00, '3 m', 20, 5200.00, 1, 0, '2026-11-14 10:00:00');

-- claims made by buyers (claims 1 to 15)
-- claim 10 and 14 were cancelled by the buyer
INSERT INTO CLAIM (lot_id, buyer_id, quantity_claimed, unit_price_at_claim, claimed_at, cancelled_at) VALUES
(1, 4, 4, 3500.00, '2026-11-20 11:30:00', NULL),
(5, 5, 20, 650.00, '2026-12-14 16:10:00', NULL),
(4, 4, 15, 1100.00, '2026-12-12 12:00:00', NULL),
(2, 12, 40, 450.00, '2026-11-24 10:15:00', NULL),
(8, 13, 200, 25.00, '2026-11-27 14:00:00', NULL),
(9, 5, 10, 900.00, '2026-12-01 11:00:00', NULL),
(13, 12, 4, 1600.00, '2026-12-13 15:20:00', NULL),
(6, 13, 3, 2400.00, '2026-12-15 10:05:00', NULL),
(11, 4, 2, 2500.00, '2026-12-03 13:40:00', NULL),
(3, 5, 5, 2200.00, '2026-12-05 17:00:00', '2026-12-05 19:30:00'),
(15, 12, 4, 1400.00, '2026-12-15 12:45:00', NULL),
(16, 13, 2, 5200.00, '2026-12-07 09:50:00', NULL),
(14, 4, 10, 300.00, '2026-12-14 10:30:00', NULL),
(10, 5, 4, 1800.00, '2026-12-09 18:20:00', '2026-12-10 09:00:00'),
(12, 12, 20, 950.00, '2026-12-16 11:15:00', NULL);

-- one escrow payment for every claim
INSERT INTO ESCROW_PAYMENT (claim_id, payment_method, payment_reference) VALUES
(1, 'Bank Transfer', 'ESC482019375'),
(2, 'JazzCash', 'ESC730551842'),
(3, 'Card', 'ESC219904417'),
(4, 'Easypaisa', 'ESC605128833'),
(5, 'Bank Transfer', 'ESC338470261'),
(6, 'Card', 'ESC917263508'),
(7, 'JazzCash', 'ESC104839726'),
(8, 'Bank Transfer', 'ESC556092384'),
(9, 'Card', 'ESC871340925'),
(10, 'Easypaisa', 'ESC243785019'),
(11, 'Bank Transfer', 'ESC698214570'),
(12, 'Card', 'ESC375902648'),
(13, 'JazzCash', 'ESC129576384'),
(14, 'Bank Transfer', 'ESC864021937'),
(15, 'Card', 'ESC452390716');

-- one delivery for every claim
-- picked up and delivered = completed, only picked up = in transit, neither = scheduled
INSERT INTO DELIVERY (claim_id, driver_id, dropoff_address, confirmation_code, verified_weight_kg, picked_up_at, delivered_at) VALUES
(1, 7, 'Block 13-D, Gulshan-e-Iqbal', '418273', 74.50, '2026-11-21 10:00:00', '2026-11-21 15:30:00'),
(2, 6, 'Khayaban-e-Ittehad, Clifton', '902614', NULL, NULL, NULL),
(3, 6, 'Block 13-D, Gulshan-e-Iqbal', '335908', 181.00, '2026-12-13 09:30:00', NULL),
(4, 7, 'Abdullah Haroon Road, Saddar', '771402', 178.00, '2026-11-25 09:00:00', '2026-11-25 13:00:00'),
(5, 7, 'Sector 8, SITE', '264519', 552.00, '2026-11-28 10:00:00', '2026-11-28 16:00:00'),
(6, 7, 'Khayaban-e-Ittehad, Clifton', '583027', 149.00, '2026-12-02 10:30:00', '2026-12-02 14:45:00'),
(7, 7, 'Abdullah Haroon Road, Saddar', '649183', 44.50, '2026-12-14 11:00:00', NULL),
(8, 6, 'Sector 8, SITE', '127650', NULL, NULL, NULL),
(9, 15, 'Block 13-D, Gulshan-e-Iqbal', '890341', 28.00, '2026-12-04 09:15:00', '2026-12-04 12:30:00'),
(10, 7, 'Khayaban-e-Ittehad, Clifton', '456728', NULL, NULL, NULL),
(11, 15, 'Abdullah Haroon Road, Saddar', '312974', NULL, NULL, NULL),
(12, 6, 'Sector 8, SITE', '538206', 91.50, '2026-12-08 10:00:00', '2026-12-08 15:10:00'),
(13, 16, 'Block 13-D, Gulshan-e-Iqbal', '704862', 176.00, '2026-12-15 09:40:00', NULL),
(14, 7, 'Khayaban-e-Ittehad, Clifton', '195037', NULL, NULL, NULL),
(15, 7, 'Abdullah Haroon Road, Saddar', '621845', NULL, NULL, NULL);
GO
