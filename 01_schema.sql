/* =====================================================
   Blood Bank Management System - Schema
   Platform : Microsoft SQL Server (T-SQL), 2016 SP1 or later

   Run order:
     01_schema.sql        (this file - drops and recreates the database)
     02_seed_data.sql
     03_modify_data.sql
     04_queries.sql
     05_advanced.sql

   WARNING: this script DROPS the BloodBankDB database if it already exists,
   so it can be re-run safely from scratch.
   ===================================================== */

USE master;
GO

IF DB_ID(N'BloodBankDB') IS NOT NULL
BEGIN
    ALTER DATABASE BloodBankDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE BloodBankDB;
END
GO

-- Default file locations are used, so the script works on any machine.
CREATE DATABASE BloodBankDB;
GO

/* ---- Optional: custom file layout (edit the paths for your machine first) ----
CREATE DATABASE BloodBankDB
ON PRIMARY
(NAME = BloodBankData,      FILENAME = 'C:\SQLData\BloodBankDB.mdf',      SIZE = 10MB, MAXSIZE = 100MB, FILEGROWTH = 10MB),
(NAME = BloodBankData_SEC1, FILENAME = 'C:\SQLData\BloodBankDB_sec1.ndf', SIZE = 10MB, MAXSIZE = 100MB, FILEGROWTH = 10MB)
LOG ON
(NAME = BloodBankLog1,      FILENAME = 'C:\SQLData\BloodBankDB_log1.ldf', SIZE = 5MB,  MAXSIZE = 50MB,  FILEGROWTH = 5MB),
(NAME = BloodBankLog2,      FILENAME = 'C:\SQLData\BloodBankDB_log2.ldf', SIZE = 5MB,  MAXSIZE = 50MB,  FILEGROWTH = 10%);
------------------------------------------------------------------------------ */

USE BloodBankDB;
GO

/* =====================================================
   Tables
   ===================================================== */

-- The 8 ABO/Rh blood groups (lookup table)
CREATE TABLE BloodType
(
    BloodTypeID INT IDENTITY(1,1),
    TypeName    VARCHAR(3) NOT NULL,
    CONSTRAINT PK_BloodType          PRIMARY KEY (BloodTypeID),
    CONSTRAINT UQ_BloodType_TypeName UNIQUE (TypeName),
    CONSTRAINT CK_BloodType_TypeName CHECK (TypeName IN ('A+','A-','B+','B-','AB+','AB-','O+','O-'))
);

CREATE TABLE Hospital
(
    HospitalID   INT IDENTITY(1,1),
    HospitalName NVARCHAR(100) NOT NULL,
    City         NVARCHAR(50)  NOT NULL,
    CONSTRAINT PK_Hospital PRIMARY KEY (HospitalID)
);

CREATE TABLE Donor
(
    DonorID          INT IDENTITY(1,1),
    FullName         NVARCHAR(100) NOT NULL,
    NationalID       CHAR(14)      NOT NULL,
    Phone            VARCHAR(15)   NOT NULL,
    BirthDate        DATE          NOT NULL,
    Gender           CHAR(1)       NOT NULL,
    RegistrationDate DATE          NOT NULL
        CONSTRAINT DF_Donor_RegistrationDate DEFAULT (GETDATE()),
    BloodTypeID      INT           NOT NULL,
    CONSTRAINT PK_Donor            PRIMARY KEY (DonorID),
    CONSTRAINT UQ_Donor_NationalID UNIQUE (NationalID),
    CONSTRAINT UQ_Donor_Phone      UNIQUE (Phone),
    CONSTRAINT CK_Donor_Gender     CHECK (Gender IN ('M','F')),
    -- digits only (a value shorter than 14 digits is space-padded by CHAR and fails this check)
    CONSTRAINT CK_Donor_NationalID CHECK (NationalID NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_Donor_Phone      CHECK (Phone NOT LIKE '%[^0-9]%'),
    CONSTRAINT FK_Donor_BloodType  FOREIGN KEY (BloodTypeID) REFERENCES BloodType (BloodTypeID)
);

-- One-to-one extension of Donor (medical details). DonorID is both the PK and the FK.
-- NationalID is intentionally NOT repeated here (it already lives in Donor) to avoid redundancy.
CREATE TABLE DonorProfile
(
    DonorID       INT           NOT NULL,
    BloodPressure VARCHAR(20)   NOT NULL,
    MedicalNotes  NVARCHAR(500) NULL,
    CONSTRAINT PK_DonorProfile       PRIMARY KEY (DonorID),
    CONSTRAINT FK_DonorProfile_Donor FOREIGN KEY (DonorID) REFERENCES Donor (DonorID) ON DELETE CASCADE
);

CREATE TABLE Donation
(
    DonationID   INT IDENTITY(1,1),
    DonorID      INT  NOT NULL,
    DonationDate DATE NOT NULL
        CONSTRAINT DF_Donation_DonationDate DEFAULT (GETDATE()),
    VolumeML     INT  NOT NULL,
    CONSTRAINT PK_Donation          PRIMARY KEY (DonationID),
    CONSTRAINT CK_Donation_VolumeML CHECK (VolumeML BETWEEN 200 AND 600),
    CONSTRAINT FK_Donation_Donor    FOREIGN KEY (DonorID) REFERENCES Donor (DonorID)
);

CREATE TABLE BloodRequest
(
    RequestID   INT IDENTITY(1,1),
    HospitalID  INT         NOT NULL,
    RequestDate DATE        NOT NULL
        CONSTRAINT DF_BloodRequest_RequestDate DEFAULT (GETDATE()),
    Status      VARCHAR(10) NOT NULL
        CONSTRAINT DF_BloodRequest_Status DEFAULT ('Pending'),
    CONSTRAINT PK_BloodRequest          PRIMARY KEY (RequestID),
    CONSTRAINT CK_BloodRequest_Status   CHECK (Status IN ('Pending','Fulfilled','Cancelled')),
    CONSTRAINT FK_BloodRequest_Hospital FOREIGN KEY (HospitalID) REFERENCES Hospital (HospitalID)
);

-- Many-to-many between BloodRequest and BloodType (composite primary key)
CREATE TABLE RequestDetail
(
    RequestID     INT NOT NULL,
    BloodTypeID   INT NOT NULL,
    QuantityUnits INT NOT NULL,
    CONSTRAINT PK_RequestDetail              PRIMARY KEY (RequestID, BloodTypeID),
    CONSTRAINT CK_RequestDetail_Quantity     CHECK (QuantityUnits >= 1),
    CONSTRAINT FK_RequestDetail_BloodRequest FOREIGN KEY (RequestID)   REFERENCES BloodRequest (RequestID),
    CONSTRAINT FK_RequestDetail_BloodType    FOREIGN KEY (BloodTypeID) REFERENCES BloodType (BloodTypeID)
);
GO

/* =====================================================
   Indexes on foreign-key columns (speeds up JOINs and FK checks)
   ===================================================== */
CREATE INDEX IX_Donor_BloodTypeID          ON Donor (BloodTypeID);
CREATE INDEX IX_Donation_DonorID_Date      ON Donation (DonorID, DonationDate) INCLUDE (VolumeML);
CREATE INDEX IX_BloodRequest_HospitalID    ON BloodRequest (HospitalID);
CREATE INDEX IX_RequestDetail_BloodTypeID  ON RequestDetail (BloodTypeID);
GO
