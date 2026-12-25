/* =====================================================
   Blood Bank Management System - Queries
   SELECT, sub-queries, joins, aggregation, views

   Run AFTER 01, 02 and 03.
   ===================================================== */

USE BloodBankDB;
GO

/* =====================================================
   Part 1: SELECT & sub-queries
   ===================================================== */

-- Q1: aliases + WHERE (AND + BETWEEN) + ORDER BY ASC
--     Male donors born in the 1990s, oldest first
SELECT d.FullName AS DonorName, d.Gender, d.BirthDate AS Born
FROM   Donor AS d
WHERE  d.Gender = 'M'
  AND  d.BirthDate BETWEEN '1990-01-01' AND '1999-12-31'
ORDER BY d.BirthDate ASC;

-- Q2: WHERE (IN + OR + LIKE) + ORDER BY DESC
--     Hospitals in Cairo / Alexandria, or any university hospital
SELECT h.HospitalName AS Hospital, h.City
FROM   Hospital AS h
WHERE  h.City IN (N'Cairo', N'Alexandria')
   OR  h.HospitalName LIKE N'%University%'
ORDER BY h.City DESC, h.HospitalName ASC;

-- Q3: scalar sub-query - donations larger than the average volume, in a date range
SELECT dn.DonationID AS ID, dn.DonorID, dn.VolumeML AS Volume, dn.DonationDate
FROM   Donation AS dn
WHERE  dn.VolumeML > (SELECT AVG(VolumeML) FROM Donation)
  AND  dn.DonationDate BETWEEN '2026-06-01' AND '2026-12-31'
ORDER BY dn.VolumeML DESC;

-- Q4: sub-query with IN - donors who donated at least once
SELECT d.FullName AS [Donor Name], d.Phone
FROM   Donor AS d
WHERE  d.DonorID IN (SELECT DonorID FROM Donation)
ORDER BY d.FullName ASC;

-- Q5: correlated sub-query with NOT EXISTS - donors who never donated
SELECT d.DonorID, d.FullName, d.RegistrationDate
FROM   Donor AS d
WHERE  NOT EXISTS (SELECT 1 FROM Donation AS dn WHERE dn.DonorID = d.DonorID)
ORDER BY d.RegistrationDate;
GO

/* =====================================================
   Part 2: Joins
   ===================================================== */

-- INNER JOIN: every donor with the name of their blood type
SELECT d.FullName, b.TypeName
FROM   Donor AS d
INNER JOIN BloodType AS b ON d.BloodTypeID = b.BloodTypeID;

-- LEFT JOIN: all donors, including those who never donated (NULL donation columns)
SELECT d.FullName, dn.DonationDate, dn.VolumeML
FROM   Donor AS d
LEFT JOIN Donation AS dn ON d.DonorID = dn.DonorID;

-- RIGHT JOIN: all blood types, even those with no donor
SELECT b.TypeName, d.FullName
FROM   Donor AS d
RIGHT JOIN BloodType AS b ON d.BloodTypeID = b.BloodTypeID;

-- FULL OUTER JOIN: all hospitals and all requests (hospitals without requests show NULL)
SELECT h.HospitalName, r.RequestID, r.Status
FROM   Hospital AS h
FULL OUTER JOIN BloodRequest AS r ON h.HospitalID = r.HospitalID;

-- Three-table join: donation + donor + blood type
SELECT d.FullName, b.TypeName, dn.DonationDate, dn.VolumeML
FROM   Donation AS dn
INNER JOIN Donor     AS d ON dn.DonorID    = d.DonorID
INNER JOIN BloodType AS b ON d.BloodTypeID = b.BloodTypeID
ORDER BY dn.DonationDate;

-- Four-table join: what each request asks for
SELECT r.RequestID, h.HospitalName, h.City, b.TypeName, rd.QuantityUnits, r.Status
FROM   BloodRequest  AS r
INNER JOIN Hospital      AS h  ON r.HospitalID  = h.HospitalID
INNER JOIN RequestDetail AS rd ON r.RequestID   = rd.RequestID
INNER JOIN BloodType     AS b  ON rd.BloodTypeID = b.BloodTypeID
ORDER BY r.RequestID, b.TypeName;
GO

/* =====================================================
   Part 3: Aggregation & grouping
   ===================================================== */

-- The five aggregate functions in one query
SELECT COUNT(*)      AS TotalDonations,
       SUM(VolumeML) AS TotalML,
       AVG(VolumeML) AS AvgML,
       MAX(VolumeML) AS MaxML,
       MIN(VolumeML) AS MinML
FROM   Donation;

-- GROUP BY: number of requests per status
SELECT Status, COUNT(*) AS NumRequests
FROM   BloodRequest
GROUP BY Status;

-- GROUP BY + HAVING: donors whose total donated volume is 900 ml or more
SELECT d.FullName, COUNT(*) AS NumDonations, SUM(dn.VolumeML) AS TotalML
FROM   Donor AS d
INNER JOIN Donation AS dn ON d.DonorID = dn.DonorID
GROUP BY d.DonorID, d.FullName
HAVING SUM(dn.VolumeML) >= 900
ORDER BY TotalML DESC;
GO

/* =====================================================
   Part 4: Business questions
   ===================================================== */

-- B1: supply - how many donations did each blood type receive?
SELECT b.TypeName, COUNT(dn.DonationID) AS Donations, ISNULL(SUM(dn.VolumeML), 0) AS TotalML
FROM   BloodType AS b
LEFT JOIN Donor    AS d  ON d.BloodTypeID = b.BloodTypeID
LEFT JOIN Donation AS dn ON dn.DonorID    = d.DonorID
GROUP BY b.TypeName
ORDER BY Donations DESC;

-- B2: demand - units requested per blood type in still-pending requests
SELECT b.TypeName, SUM(rd.QuantityUnits) AS PendingUnits
FROM   RequestDetail AS rd
INNER JOIN BloodRequest AS r ON r.RequestID    = rd.RequestID
INNER JOIN BloodType    AS b ON b.BloodTypeID  = rd.BloodTypeID
WHERE  r.Status = 'Pending'
GROUP BY b.TypeName
ORDER BY PendingUnits DESC;

-- B3: top 5 hospitals by number of requests
SELECT TOP 5 h.HospitalName, h.City, COUNT(r.RequestID) AS NumRequests
FROM   Hospital AS h
LEFT JOIN BloodRequest AS r ON r.HospitalID = h.HospitalID
GROUP BY h.HospitalID, h.HospitalName, h.City
ORDER BY NumRequests DESC, h.HospitalName;

-- B4: donors who can donate again today (never donated, or last donation 56+ days ago)
SELECT d.DonorID, d.FullName, MAX(dn.DonationDate) AS LastDonation
FROM   Donor AS d
LEFT JOIN Donation AS dn ON dn.DonorID = d.DonorID
GROUP BY d.DonorID, d.FullName
HAVING MAX(dn.DonationDate) IS NULL
    OR DATEDIFF(DAY, MAX(dn.DonationDate), GETDATE()) >= 56
ORDER BY LastDonation;
GO

/* =====================================================
   Part 5: Views
   (CREATE VIEW must be the first statement in its batch, hence the GO separators)
   ===================================================== */

-- View on a single table: female donors
CREATE OR ALTER VIEW vw_FemaleDonors
AS
SELECT DonorID, FullName, Phone
FROM   Donor
WHERE  Gender = 'F';
GO

-- View with JOIN + GROUP BY: totals per donor
CREATE OR ALTER VIEW vw_DonorTotals
AS
SELECT d.DonorID, d.FullName,
       COUNT(dn.DonationID) AS NumDonations,
       SUM(dn.VolumeML)     AS TotalML
FROM   Donor AS d
INNER JOIN Donation AS dn ON d.DonorID = dn.DonorID
GROUP BY d.DonorID, d.FullName;
GO

SELECT * FROM vw_FemaleDonors;
SELECT * FROM vw_DonorTotals ORDER BY TotalML DESC;
GO

-- Dropping a view (a throw-away view, so the real ones above stay available)
CREATE VIEW vw_TempDemo AS SELECT HospitalID, HospitalName FROM Hospital;
GO
DROP VIEW vw_TempDemo;
GO
