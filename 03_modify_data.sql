/* =====================================================
   Blood Bank Management System - Modifying Data
   INSERT / UPDATE / DELETE / TRUNCATE

   Run AFTER 01_schema.sql and 02_seed_data.sql.
   Run it ONCE on a fresh database (re-running would violate the UNIQUE constraints).
   Statements look rows up by name / NationalID instead of hard-coded IDs
   wherever the rows are created by this script itself.
   ===================================================== */

USE BloodBankDB;
GO

/* =====================================================
   Part 1: INSERT
   ===================================================== */

-- Multi-row INSERT: 4 new hospitals (the seed script already created 55)
INSERT INTO Hospital (HospitalName, City)
VALUES (N'Abou El Reesh Children Hospital', N'Cairo'),
       (N'Nile Delta Medical Center',       N'Mansoura'),
       (N'Aswan Heart Center',              N'Aswan'),
       (N'Under Construction Hospital',     N'Giza');   -- deleted again in the DELETE section

-- New donors (BloodTypeID must already exist: 1 = A+, 3 = B+, 5 = AB+, 7 = O+)
INSERT INTO Donor (FullName, NationalID, Phone, BirthDate, Gender, BloodTypeID)
VALUES (N'Youssef Ibrahim Hassan', '29903031234571', '01055555555', '1999-03-03', 'M', 1),
       (N'Nourhan Ahmed Samir',    '30101011234572', '01066666666', '2001-01-01', 'F', 7),
       (N'Karim Omar Mostafa',     '29604041234573', '01077777777', '1996-04-04', 'M', 5),
       (N'Heba Mahmoud Reda',      '29808081234574', '01088888888', '1998-08-08', 'F', 3);

-- New donations: existing donors 2, 3, 4 (from the seed data) and one of the new donors
INSERT INTO Donation (DonorID, DonationDate, VolumeML)
VALUES (4, '2026-10-20', 450),
       (2, '2026-11-05', 350),
       (3, '2026-11-12', 400),
       ((SELECT DonorID FROM Donor WHERE NationalID = '29903031234571'), '2026-11-20', 500);

-- New blood requests, each with its details.
-- SCOPE_IDENTITY() returns the RequestID that was just generated.
DECLARE @ReqA INT, @ReqB INT, @ReqC INT;

INSERT INTO BloodRequest (HospitalID, RequestDate, Status)
VALUES ((SELECT HospitalID FROM Hospital WHERE HospitalName = N'Abou El Reesh Children Hospital'), '2026-11-02', 'Pending');
SET @ReqA = SCOPE_IDENTITY();

INSERT INTO BloodRequest (HospitalID, RequestDate, Status)
VALUES ((SELECT HospitalID FROM Hospital WHERE HospitalName = N'Nile Delta Medical Center'), '2026-11-10', 'Fulfilled');
SET @ReqB = SCOPE_IDENTITY();

INSERT INTO BloodRequest (HospitalID, RequestDate, Status)
VALUES ((SELECT HospitalID FROM Hospital WHERE HospitalName = N'Cairo General Hospital'), '2026-11-15', 'Cancelled');
SET @ReqC = SCOPE_IDENTITY();

INSERT INTO RequestDetail (RequestID, BloodTypeID, QuantityUnits)
VALUES (@ReqA, 1, 2),
       (@ReqB, 7, 4),
       (@ReqC, 2, 1);
GO

/* =====================================================
   Part 2: UPDATE
   ===================================================== */

-- UPDATE 1: close a pending request
UPDATE BloodRequest
SET    Status = 'Fulfilled'
WHERE  RequestID = 2;

-- UPDATE 2: change a donor's phone number
UPDATE Donor
SET    Phone = '01012345678'
WHERE  DonorID = 4;
GO

/* =====================================================
   Part 3: DELETE
   ===================================================== */

-- DELETE 1: remove a hospital that has no requests (otherwise the foreign key blocks it)
DELETE FROM Hospital
WHERE  HospitalName = N'Under Construction Hospital';

-- DELETE 2: remove donations below 400 ml
DELETE FROM Donation
WHERE  VolumeML < 400;
GO

/* =====================================================
   Part 4: TRUNCATE (on a scratch table with no foreign keys)
   ===================================================== */

CREATE TABLE Donor_Copy
(
    CopyID   INT IDENTITY(1,1) PRIMARY KEY,
    FullName NVARCHAR(100),
    Phone    VARCHAR(15)
);

INSERT INTO Donor_Copy (FullName, Phone)
VALUES (N'Copy 1', '01000000001'),
       (N'Copy 2', '01000000002'),
       (N'Copy 3', '01000000003');

SELECT * FROM Donor_Copy;       -- 3 rows
TRUNCATE TABLE Donor_Copy;      -- removes all rows at once and resets the identity counter
SELECT * FROM Donor_Copy;       -- empty
DROP TABLE Donor_Copy;          -- remove the scratch table
GO

-- Row counts after all changes
SELECT 'BloodType' AS TableName, COUNT(*) AS Total FROM BloodType
UNION SELECT 'Hospital',      COUNT(*) FROM Hospital
UNION SELECT 'Donor',         COUNT(*) FROM Donor
UNION SELECT 'DonorProfile',  COUNT(*) FROM DonorProfile
UNION SELECT 'Donation',      COUNT(*) FROM Donation
UNION SELECT 'BloodRequest',  COUNT(*) FROM BloodRequest
UNION SELECT 'RequestDetail', COUNT(*) FROM RequestDetail;
GO
