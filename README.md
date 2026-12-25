# Blood Bank Management System (SQL Server)

![Thumbnail](Thumbnail.png)

A relational database for a blood bank, written in T-SQL. It tracks donors, their donations, hospitals and the blood requests hospitals send, and it enforces a real-world rule: a donor must wait **56 days** between donations.

The project covers schema design with constraints, sample data, DML, queries (joins, sub-queries, aggregation, views) and some advanced T-SQL (function, trigger, stored procedures, transactions).

## Tech stack

- Microsoft SQL Server 2016 SP1 or later (developed against SQL Server Express)
- T-SQL
- SSMS or Azure Data Studio (or `sqlcmd`)

## Entity-relationship diagram

```mermaid
erDiagram
    BloodType   ||--o{ Donor         : "has"
    Donor       ||--o| DonorProfile  : "has details"
    Donor       ||--o{ Donation      : "makes"
    Hospital    ||--o{ BloodRequest  : "sends"
    BloodRequest ||--|{ RequestDetail : "contains"
    BloodType   ||--o{ RequestDetail : "requested as"

    BloodType {
        int BloodTypeID PK
        varchar TypeName UK
    }
    Hospital {
        int HospitalID PK
        nvarchar HospitalName
        nvarchar City
    }
    Donor {
        int DonorID PK
        nvarchar FullName
        char NationalID UK
        varchar Phone UK
        date BirthDate
        char Gender
        date RegistrationDate
        int BloodTypeID FK
    }
    DonorProfile {
        int DonorID PK, FK
        varchar BloodPressure
        nvarchar MedicalNotes
    }
    Donation {
        int DonationID PK
        int DonorID FK
        date DonationDate
        int VolumeML
    }
    BloodRequest {
        int RequestID PK
        int HospitalID FK
        date RequestDate
        varchar Status
    }
    RequestDetail {
        int RequestID PK, FK
        int BloodTypeID PK, FK
        int QuantityUnits
    }
```

## Repository structure

| File | What it does |
|---|---|
| `01_schema.sql` | Drops and recreates `BloodBankDB`; creates tables, constraints and indexes |
| `02_seed_data.sql` | Fake sample data: 55 hospitals, 55 donors, 60 donations, 50 requests |
| `03_modify_data.sql` | `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE` examples |
| `04_queries.sql` | Sub-queries, joins, aggregation, business questions, views |
| `05_advanced.sql` | Function, trigger, stored procedures, transactions, reporting view |

## How to run

1. Open the scripts in SSMS (or Azure Data Studio) connected to a SQL Server instance.
2. Run them in order: `01` → `02` → `03` → `04` → `05`.

Or from the command line:

```bash
sqlcmd -S localhost\SQLEXPRESS -E -i 01_schema.sql
sqlcmd -S localhost\SQLEXPRESS -E -i 02_seed_data.sql
sqlcmd -S localhost\SQLEXPRESS -E -i 03_modify_data.sql
sqlcmd -S localhost\SQLEXPRESS -E -i 04_queries.sql
sqlcmd -S localhost\SQLEXPRESS -E -i 05_advanced.sql
```

`01_schema.sql` drops the `BloodBankDB` database if it already exists, so the whole project can be rebuilt from scratch at any time. `03_modify_data.sql` is meant to be run once per fresh database.

## What it demonstrates

- **Design:** primary / foreign keys, a one-to-one table (`DonorProfile`), a many-to-many link table with a composite key (`RequestDetail`), lookup table (`BloodType`).
- **Constraints:** `UNIQUE`, `CHECK`, `DEFAULT`, `NOT NULL`, `ON DELETE CASCADE`.
- **Indexes** on foreign-key columns used in joins.
- **Queries:** `INNER` / `LEFT` / `RIGHT` / `FULL OUTER` joins, scalar and correlated sub-queries (`IN`, `NOT EXISTS`), `GROUP BY` / `HAVING`, aggregate functions.
- **Views:** simple and aggregated views, plus a supply-vs-demand report.
- **Programmability:** scalar function, `AFTER INSERT` trigger, stored procedures with `TRY...CATCH`, transactions and `THROW`.

## Example: the 56-day rule

```sql
-- Rejected if the donor's last donation was less than 56 days before @DonationDate
EXEC dbo.usp_RegisterDonation @DonorID = 1, @VolumeML = 450, @DonationDate = '2026-12-01';
-- Error 50003: Donor is not eligible yet (56-day rule).
```

(The exact outcome depends on the donor's last donation date; `05_advanced.sql` contains a self-contained demo.)

Even if someone bypasses the procedure and inserts directly into `Donation`, the trigger `trg_Donation_MinInterval` rejects the row.

## Design notes and assumptions

- All data is fake and randomly generated.
- `NationalID` lives only in `Donor`; `DonorProfile` does not repeat it (avoids redundancy).
- `vw_BloodSupplyVsDemand` uses a simplified model: one donation equals one unit, and used or expired units are not tracked.
- Donations are limited to 200-600 ml by a `CHECK` constraint.

## License

MIT - see [LICENSE](LICENSE).
