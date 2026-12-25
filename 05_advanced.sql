/* =====================================================
   Blood Bank Management System - Advanced T-SQL
   Function, trigger, stored procedures, transactions, reporting view

   Business rule used here: a donor must wait at least 56 days between whole-blood donations.

   Run AFTER 01 - 04.
   ===================================================== */

USE BloodBankDB;
GO

/* ---------- Scalar function: when may this donor donate next? ---------- */
CREATE OR ALTER FUNCTION dbo.fn_NextEligibleDate (@DonorID INT)
RETURNS DATE
AS
BEGIN
    DECLARE @LastDonation DATE;

    SELECT @LastDonation = MAX(DonationDate)
    FROM   Donation
    WHERE  DonorID = @DonorID;

    RETURN DATEADD(DAY, 56, @LastDonation);   -- NULL when the donor has never donated
END
GO

/* ---------- Trigger: enforce the 56-day rule no matter how rows are inserted ---------- */
CREATE OR ALTER TRIGGER dbo.trg_Donation_MinInterval
ON Donation
AFTER INSERT
AS
BEGIN
    SET NOCOUNT ON;

    -- Handles multi-row inserts: compare every new row with every other donation of the same donor
    IF EXISTS (SELECT 1
               FROM   inserted AS i
               INNER JOIN Donation AS d
                       ON d.DonorID    = i.DonorID
                      AND d.DonationID <> i.DonationID
               WHERE  ABS(DATEDIFF(DAY, d.DonationDate, i.DonationDate)) < 56)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, 'A donor must wait at least 56 days between donations.', 1;
    END
END
GO

/* ---------- Stored procedure: register a donation (transaction + TRY...CATCH) ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_RegisterDonation
    @DonorID       INT,
    @VolumeML      INT,
    @DonationDate  DATE = NULL,          -- defaults to today
    @NewDonationID INT  = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        IF @DonationDate IS NULL
            SET @DonationDate = CAST(GETDATE() AS DATE);

        IF NOT EXISTS (SELECT 1 FROM Donor WHERE DonorID = @DonorID)
            THROW 50002, 'Donor not found.', 1;

        IF @DonationDate > CAST(GETDATE() AS DATE)
            THROW 50004, 'Donation date cannot be in the future.', 1;

        IF @DonationDate < dbo.fn_NextEligibleDate(@DonorID)
            THROW 50003, 'Donor is not eligible yet (56-day rule).', 1;

        BEGIN TRANSACTION;

            INSERT INTO Donation (DonorID, DonationDate, VolumeML)
            VALUES (@DonorID, @DonationDate, @VolumeML);

            SET @NewDonationID = SCOPE_IDENTITY();

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;                           -- re-raise the original error to the caller
    END CATCH
END
GO

/* ---------- Stored procedure: close a pending request ---------- */
CREATE OR ALTER PROCEDURE dbo.usp_UpdateRequestStatus
    @RequestID INT,
    @NewStatus VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

            DECLARE @Current VARCHAR(10);

            SELECT @Current = Status
            FROM   BloodRequest WITH (UPDLOCK)
            WHERE  RequestID = @RequestID;

            IF @Current IS NULL
                THROW 50010, 'Request not found.', 1;

            IF @Current <> 'Pending'
                THROW 50011, 'Only Pending requests can be changed.', 1;

            IF @NewStatus NOT IN ('Fulfilled', 'Cancelled')
                THROW 50012, 'New status must be Fulfilled or Cancelled.', 1;

            UPDATE BloodRequest
            SET    Status = @NewStatus
            WHERE  RequestID = @RequestID;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END
GO

/* ---------- Reporting view: donated units vs pending demand per blood type ----------
   Simplified model: one donation = one unit; usage and expiry of units are not tracked. */
CREATE OR ALTER VIEW dbo.vw_BloodSupplyVsDemand
AS
SELECT bt.TypeName,
       ISNULL(s.DonatedUnits, 0)                          AS DonatedUnits,
       ISNULL(p.PendingUnits, 0)                          AS PendingUnits,
       ISNULL(s.DonatedUnits, 0) - ISNULL(p.PendingUnits, 0) AS Balance,
       CASE WHEN ISNULL(s.DonatedUnits, 0) >= ISNULL(p.PendingUnits, 0)
            THEN 'OK' ELSE 'SHORTAGE' END                 AS StockStatus
FROM   BloodType AS bt
LEFT JOIN (SELECT d.BloodTypeID, COUNT(*) AS DonatedUnits
           FROM   Donation AS dn
           INNER JOIN Donor AS d ON d.DonorID = dn.DonorID
           GROUP BY d.BloodTypeID) AS s ON s.BloodTypeID = bt.BloodTypeID
LEFT JOIN (SELECT rd.BloodTypeID, SUM(rd.QuantityUnits) AS PendingUnits
           FROM   RequestDetail AS rd
           INNER JOIN BloodRequest AS r ON r.RequestID = rd.RequestID
           WHERE  r.Status = 'Pending'
           GROUP BY rd.BloodTypeID) AS p ON p.BloodTypeID = bt.BloodTypeID;
GO

/* =====================================================
   Demo - run these one block at a time
   ===================================================== */

-- 1) Reporting view
SELECT * FROM dbo.vw_BloodSupplyVsDemand ORDER BY Balance;
GO

-- 2) Function: next eligible date for the first 5 donors
SELECT TOP 5 DonorID, FullName, dbo.fn_NextEligibleDate(DonorID) AS NextEligibleDate
FROM   Donor
ORDER BY DonorID;
GO

-- 3) The 56-day rule rejects a donation 10 days after the donor's last one (procedure check)
DECLARE @TooEarly DATE = DATEADD(DAY, 10, (SELECT MAX(DonationDate) FROM Donation WHERE DonorID = 1));
BEGIN TRY
    EXEC dbo.usp_RegisterDonation @DonorID = 1, @VolumeML = 450, @DonationDate = @TooEarly;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH

-- 3b) Same rule, but inserting directly into the table: the trigger catches it
BEGIN TRY
    INSERT INTO Donation (DonorID, DonationDate, VolumeML) VALUES (1, @TooEarly, 450);
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- 4) A valid donation (donor 45 has never donated). Wrapped in a transaction and rolled back
--    so the demo leaves the data unchanged.
BEGIN TRANSACTION;
    DECLARE @NewID INT;
    EXEC dbo.usp_RegisterDonation @DonorID = 45, @VolumeML = 450, @NewDonationID = @NewID OUTPUT;
    SELECT * FROM Donation WHERE DonationID = @NewID;
ROLLBACK TRANSACTION;
GO

-- 5) Request 2 was already fulfilled in 03_modify_data.sql, so it cannot be changed again
BEGIN TRY
    EXEC dbo.usp_UpdateRequestStatus @RequestID = 2, @NewStatus = 'Cancelled';
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS ErrorNumber, ERROR_MESSAGE() AS ErrorMessage;
END CATCH
GO

-- 6) Closing a Pending request (rolled back, data unchanged)
BEGIN TRANSACTION;
    DECLARE @PendingID INT = (SELECT TOP 1 RequestID FROM BloodRequest WHERE Status = 'Pending' ORDER BY RequestID);
    EXEC dbo.usp_UpdateRequestStatus @RequestID = @PendingID, @NewStatus = 'Fulfilled';
    SELECT RequestID, Status FROM BloodRequest WHERE RequestID = @PendingID;
ROLLBACK TRANSACTION;
GO
