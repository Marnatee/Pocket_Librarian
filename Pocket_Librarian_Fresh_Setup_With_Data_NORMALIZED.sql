/*
    Pocket Librarian - Normalized Fresh Database Setup With Data

    PURPOSE
    -------
    Creates a brand-new Pocket-Librarian-DB using the normalized database
    structure agreed for the current Pocket Librarian design.

    IMPORTANT
    ---------
    * This is a FRESH INSTALL script, not an upgrade/migration script.
    * It will NOT modify an existing Pocket-Librarian-DB.
    * If Pocket-Librarian-DB already exists, the script stops before creating
      or changing any project tables.
    * The current inventory model is aggregate-only:
        Books.TotalCopies
        Books.CopiesAvailable
      There is intentionally NO dbo.BookCopies table.
    * Reservation statuses are:
        Pending
        ReadyForPickup
        CheckedOut
        ReturnPending
        Returned
        Cancelled
    * No DateCheckedOut column is created. The project should display
      DateReserved as the reservation date rather than calling it a checkout date.
    * Workflow tables are normalized so data reachable through foreign keys is
      not duplicated as stored columns.

    SEEDED DATA
    -----------
    * 7 development users with the existing exported password hashes.
    * 10 featured catalogue books and their author/genre relationships.
    * No operational reservations/tasks/notifications/donations are seeded.
    * Because there are no active reservations in a fresh install,
      CopiesAvailable initially equals TotalCopies for every seeded book.
*/

USE [master];
GO

SET NOEXEC OFF;
GO

/* Safety guard: this script must never alter an existing project database. */
IF DB_ID(N'Pocket-Librarian-DB') IS NOT NULL
BEGIN
    RAISERROR(
        'Pocket-Librarian-DB already exists. This is a fresh-install script and will not modify it. Use a separate migration script or remove/rename the existing database intentionally first.',
        16,
        1
    );
    SET NOEXEC ON;
END;
GO

CREATE DATABASE [Pocket-Librarian-DB];
GO

/* If creation failed, prevent every later batch from executing elsewhere. */
IF DB_ID(N'Pocket-Librarian-DB') IS NULL
BEGIN
    RAISERROR(
        'Pocket-Librarian-DB could not be created. Setup has been stopped before any schema changes were attempted.',
        16,
        1
    );
    SET NOEXEC ON;
END;
GO

USE [Pocket-Librarian-DB];
GO

/* Second safety guard: verify the active database context before schema work. */
IF DB_NAME() <> N'Pocket-Librarian-DB'
BEGIN
    RAISERROR(
        'Safety check failed: the active database is not Pocket-Librarian-DB. Setup has been stopped.',
        16,
        1
    );
    SET NOEXEC ON;
END;
GO

SET ANSI_NULLS ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET ARITHABORT ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET QUOTED_IDENTIFIER ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;
SET NOCOUNT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* ============================================================
       1. Identity and catalogue tables
       ============================================================ */

    CREATE TABLE dbo.Users
    (
        UserID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Users PRIMARY KEY,
        FirstName NVARCHAR(50) NOT NULL,
        LastName NVARCHAR(50) NOT NULL,
        Email NVARCHAR(255) NOT NULL,
        PasswordHash NVARCHAR(255) NOT NULL,
        Role NVARCHAR(20) NOT NULL
            CONSTRAINT DF_Users_Role DEFAULT N'Member',
        CONSTRAINT CK_Users_Role
            CHECK (Role IN (N'Member', N'Staff'))
    );

    CREATE UNIQUE INDEX UX_Users_Email
        ON dbo.Users(Email);

    CREATE TABLE dbo.Authors
    (
        AuthorID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Authors PRIMARY KEY,
        FirstName NVARCHAR(100) NOT NULL,
        LastName NVARCHAR(100) NOT NULL
    );

    CREATE TABLE dbo.Genres
    (
        GenreID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Genres PRIMARY KEY,
        GenreName NVARCHAR(100) NOT NULL
    );

    CREATE UNIQUE INDEX UX_Genres_GenreName
        ON dbo.Genres(GenreName);

    CREATE TABLE dbo.Books
    (
        BookID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Books PRIMARY KEY,
        ISBN NVARCHAR(30) NULL,
        Title NVARCHAR(300) NOT NULL,
        Description NVARCHAR(MAX) NULL,
        TotalCopies INT NOT NULL
            CONSTRAINT DF_Books_TotalCopies DEFAULT 0,
        CopiesAvailable INT NOT NULL
            CONSTRAINT DF_Books_CopiesAvailable DEFAULT 0,
        PublicationYear INT NULL,
        ConditionSummary NVARCHAR(100) NULL,
        CoverImagePath NVARCHAR(500) NULL,
        SourceType NVARCHAR(100) NOT NULL
            CONSTRAINT DF_Books_SourceType DEFAULT N'Library acquisition',
        CONSTRAINT CK_Books_Inventory
            CHECK
            (
                TotalCopies >= 0
                AND CopiesAvailable >= 0
                AND CopiesAvailable <= TotalCopies
            ),
        CONSTRAINT CK_Books_PublicationYear
            CHECK (PublicationYear IS NULL OR PublicationYear BETWEEN 0 AND 9999)
    );

    CREATE INDEX IX_Books_Title
        ON dbo.Books(Title);

    CREATE TABLE dbo.BookAuthors
    (
        BookID INT NOT NULL,
        AuthorID INT NOT NULL,
        CONSTRAINT PK_BookAuthors PRIMARY KEY (BookID, AuthorID),
        CONSTRAINT FK_BookAuthors_Books
            FOREIGN KEY (BookID) REFERENCES dbo.Books(BookID),
        CONSTRAINT FK_BookAuthors_Authors
            FOREIGN KEY (AuthorID) REFERENCES dbo.Authors(AuthorID)
    );

    CREATE TABLE dbo.BookGenres
    (
        BookID INT NOT NULL,
        GenreID INT NOT NULL,
        CONSTRAINT PK_BookGenres PRIMARY KEY (BookID, GenreID),
        CONSTRAINT FK_BookGenres_Books
            FOREIGN KEY (BookID) REFERENCES dbo.Books(BookID),
        CONSTRAINT FK_BookGenres_Genres
            FOREIGN KEY (GenreID) REFERENCES dbo.Genres(GenreID)
    );

    /* ============================================================
       2. Reservations and notifications
       ============================================================ */

    CREATE TABLE dbo.Reservations
    (
        ReservationID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Reservations PRIMARY KEY,
        UserID INT NOT NULL,
        BookID INT NOT NULL,
        DateReserved DATETIME2 NOT NULL
            CONSTRAINT DF_Reservations_DateReserved DEFAULT SYSUTCDATETIME(),
        DateReturned DATETIME2 NULL,
        ReservationStatus NVARCHAR(30) NOT NULL
            CONSTRAINT DF_Reservations_Status DEFAULT N'Pending',
        CONSTRAINT CK_Reservations_Status
            CHECK
            (
                ReservationStatus IN
                (
                    N'Pending',
                    N'ReadyForPickup',
                    N'CheckedOut',
                    N'ReturnPending',
                    N'Returned',
                    N'Cancelled'
                )
            ),
        CONSTRAINT FK_Reservations_Users
            FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_Reservations_Books
            FOREIGN KEY (BookID) REFERENCES dbo.Books(BookID)
    );

    CREATE INDEX IX_Reservations_UserID_DateReserved
        ON dbo.Reservations(UserID, DateReserved DESC);

    /*
       A user may have only one ACTIVE reservation for a given book.
       Returned and Cancelled history is intentionally excluded so the same
       member can reserve that title again later.
    */
    CREATE UNIQUE INDEX UX_Reservations_User_Book_Active
        ON dbo.Reservations(UserID, BookID)
        WHERE ReservationStatus IN
        (
            N'Pending',
            N'ReadyForPickup',
            N'CheckedOut',
            N'ReturnPending'
        );

    CREATE TABLE dbo.Notifications
    (
        NotificationID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_Notifications PRIMARY KEY,
        UserID INT NOT NULL,
        Title NVARCHAR(200) NOT NULL,
        MessageText NVARCHAR(1000) NOT NULL,
        CreatedDate DATETIME2 NOT NULL
            CONSTRAINT DF_Notifications_CreatedDate DEFAULT SYSUTCDATETIME(),
        IsRead BIT NOT NULL
            CONSTRAINT DF_Notifications_IsRead DEFAULT 0,
        CONSTRAINT FK_Notifications_Users
            FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_Notifications_UserID_CreatedDate
        ON dbo.Notifications(UserID, CreatedDate DESC);

    /* ============================================================
       3. Fulfillment, returns, and support

       Normalization notes:
       - FulfillmentTasks stores ReservationID rather than repeating the
         reservation's UserID, BookID, title, or member name.
       - ReturnTasks stores BookID but not a duplicate BookTitle.
       - ReturnActions stores FoundBookID but not a duplicate title, and
         support-ticket text is stored only in SupportTickets.
       - SupportTickets reaches the associated book through ReturnTaskID.
       ============================================================ */

    CREATE TABLE dbo.FulfillmentTasks
    (
        FulfillmentTaskID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_FulfillmentTasks PRIMARY KEY,
        ReservationID INT NOT NULL,
        AssignedStaffID INT NULL,
        Status NVARCHAR(50) NOT NULL
            CONSTRAINT DF_FulfillmentTasks_Status DEFAULT N'Pending',
        DateCreated DATETIME2 NOT NULL
            CONSTRAINT DF_FulfillmentTasks_DateCreated DEFAULT SYSUTCDATETIME(),
        DateAssigned DATETIME2 NULL,
        DateFulfilled DATETIME2 NULL,
        CONSTRAINT CK_FulfillmentTasks_Status
            CHECK (Status IN (N'Pending', N'InProgress', N'Completed', N'Cancelled')),
        CONSTRAINT FK_FulfillmentTasks_Reservations
            FOREIGN KEY (ReservationID) REFERENCES dbo.Reservations(ReservationID),
        CONSTRAINT FK_FulfillmentTasks_AssignedStaff
            FOREIGN KEY (AssignedStaffID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_FulfillmentTasks_Status_DateCreated
        ON dbo.FulfillmentTasks(Status, DateCreated);

    CREATE INDEX IX_FulfillmentTasks_AssignedStaff_Status
        ON dbo.FulfillmentTasks(AssignedStaffID, Status);

    CREATE TABLE dbo.ReturnTasks
    (
        ReturnTaskID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_ReturnTasks PRIMARY KEY,
        ReservationID INT NULL,
        BookID INT NOT NULL,
        AssignedStaffID INT NULL,
        ShelfLocation NVARCHAR(200) NOT NULL
            CONSTRAINT DF_ReturnTasks_ShelfLocation DEFAULT N'Unassigned',
        Status NVARCHAR(50) NOT NULL
            CONSTRAINT DF_ReturnTasks_Status DEFAULT N'Pending',
        DateCreated DATETIME2 NOT NULL
            CONSTRAINT DF_ReturnTasks_DateCreated DEFAULT SYSUTCDATETIME(),
        DateClaimed DATETIME2 NULL,
        DateCompleted DATETIME2 NULL,
        CONSTRAINT CK_ReturnTasks_Status
            CHECK (Status IN (N'Pending', N'InProgress', N'Completed')),
        CONSTRAINT FK_ReturnTasks_Reservations
            FOREIGN KEY (ReservationID) REFERENCES dbo.Reservations(ReservationID),
        CONSTRAINT FK_ReturnTasks_Books
            FOREIGN KEY (BookID) REFERENCES dbo.Books(BookID),
        CONSTRAINT FK_ReturnTasks_AssignedStaff
            FOREIGN KEY (AssignedStaffID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_ReturnTasks_Status_DateCreated
        ON dbo.ReturnTasks(Status, DateCreated);

    CREATE INDEX IX_ReturnTasks_AssignedStaff_Status
        ON dbo.ReturnTasks(AssignedStaffID, Status);

    CREATE TABLE dbo.ReturnActions
    (
        ReturnActionID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_ReturnActions PRIMARY KEY,
        ReturnTaskID INT NOT NULL,
        ActionType NVARCHAR(50) NOT NULL,
        FoundBookID INT NULL,
        FoundBookShelfLocation NVARCHAR(200) NULL,
        DateActioned DATETIME2 NOT NULL
            CONSTRAINT DF_ReturnActions_DateActioned DEFAULT SYSUTCDATETIME(),
        StaffID INT NOT NULL,
        CONSTRAINT CK_ReturnActions_ActionType
            CHECK (ActionType IN (N'Complete', N'AnotherBook', N'BadCondition', N'Other')),
        CONSTRAINT FK_ReturnActions_ReturnTasks
            FOREIGN KEY (ReturnTaskID) REFERENCES dbo.ReturnTasks(ReturnTaskID),
        CONSTRAINT FK_ReturnActions_FoundBook
            FOREIGN KEY (FoundBookID) REFERENCES dbo.Books(BookID),
        CONSTRAINT FK_ReturnActions_Staff
            FOREIGN KEY (StaffID) REFERENCES dbo.Users(UserID)
    );

    CREATE TABLE dbo.SupportTickets
    (
        SupportTicketID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_SupportTickets PRIMARY KEY,
        ReturnTaskID INT NOT NULL,
        CreatedByStaffID INT NOT NULL,
        AssignedStaffID INT NULL,
        Description NVARCHAR(MAX) NOT NULL,
        Status NVARCHAR(50) NOT NULL
            CONSTRAINT DF_SupportTickets_Status DEFAULT N'Open',
        DateCreated DATETIME2 NOT NULL
            CONSTRAINT DF_SupportTickets_DateCreated DEFAULT SYSUTCDATETIME(),
        DateResolved DATETIME2 NULL,
        ResolutionNotes NVARCHAR(MAX) NULL,
        CONSTRAINT CK_SupportTickets_Status
            CHECK (Status IN (N'Open', N'InProgress', N'Resolved', N'Closed')),
        CONSTRAINT FK_SupportTickets_ReturnTasks
            FOREIGN KEY (ReturnTaskID) REFERENCES dbo.ReturnTasks(ReturnTaskID),
        CONSTRAINT FK_SupportTickets_CreatedByStaff
            FOREIGN KEY (CreatedByStaffID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_SupportTickets_AssignedStaff
            FOREIGN KEY (AssignedStaffID) REFERENCES dbo.Users(UserID)
    );

    CREATE INDEX IX_SupportTickets_Status_DateCreated
        ON dbo.SupportTickets(Status, DateCreated);

    CREATE INDEX IX_SupportTickets_AssignedStaff_Status
        ON dbo.SupportTickets(AssignedStaffID, Status);

    /* ============================================================
       4. Book donations

       VerificationStatus is the single persisted donation workflow status.
       Any friendlier display wording belongs in application presentation logic.
       ============================================================ */

    CREATE TABLE dbo.BookDonations
    (
        DonationID INT IDENTITY(1,1) NOT NULL
            CONSTRAINT PK_BookDonations PRIMARY KEY,
        UserID INT NULL,
        Title NVARCHAR(255) NOT NULL,
        Author NVARCHAR(255) NULL,
        ISBN NVARCHAR(20) NULL,
        Genre NVARCHAR(100) NULL,
        PublicationYear INT NULL,
        Description NVARCHAR(MAX) NULL,
        BookCondition NVARCHAR(100) NULL,
        NumberOfCopies INT NOT NULL
            CONSTRAINT DF_BookDonations_NumberOfCopies DEFAULT 1,
        CoverImage VARBINARY(MAX) NULL,
        CoverImageContentType NVARCHAR(100) NULL,
        CoverImageFileName NVARCHAR(255) NULL,
        CoverImagePath NVARCHAR(500) NULL,
        SourceType NVARCHAR(100) NOT NULL
            CONSTRAINT DF_BookDonations_SourceType DEFAULT N'Member donation',
        DonationComments NVARCHAR(MAX) NULL,
        VerificationStatus NVARCHAR(50) NOT NULL
            CONSTRAINT DF_BookDonations_VerificationStatus DEFAULT N'Pending',
        SubmittedAt DATETIME2 NOT NULL
            CONSTRAINT DF_BookDonations_SubmittedAt DEFAULT SYSUTCDATETIME(),
        ReviewedByUserID INT NULL,
        ReviewedAt DATETIME2 NULL,
        ReviewNotes NVARCHAR(MAX) NULL,
        ApprovedBookID INT NULL,
        CONSTRAINT CK_BookDonations_NumberOfCopies
            CHECK (NumberOfCopies BETWEEN 1 AND 1000),
        CONSTRAINT CK_BookDonations_PublicationYear
            CHECK (PublicationYear IS NULL OR PublicationYear BETWEEN 0 AND 9999),
        CONSTRAINT CK_BookDonations_BookCondition
            CHECK
            (
                BookCondition IS NULL
                OR BookCondition IN (N'Like New', N'Good', N'Fair', N'Poor')
            ),
        CONSTRAINT CK_BookDonations_VerificationStatus
            CHECK
            (
                VerificationStatus IN
                (N'Pending', N'Verified', N'Approved', N'Rejected', N'Archived')
            ),
        CONSTRAINT FK_BookDonations_Users
            FOREIGN KEY (UserID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_BookDonations_ReviewedByUser
            FOREIGN KEY (ReviewedByUserID) REFERENCES dbo.Users(UserID),
        CONSTRAINT FK_BookDonations_ApprovedBook
            FOREIGN KEY (ApprovedBookID) REFERENCES dbo.Books(BookID)
    );

    CREATE INDEX IX_BookDonations_VerificationStatus
        ON dbo.BookDonations(VerificationStatus, SubmittedAt);

    /* ============================================================
       5. Seed development users
       ============================================================ */

    SET IDENTITY_INSERT dbo.Users ON;

    INSERT dbo.Users
        (UserID, FirstName, LastName, Email, PasswordHash, Role)
    VALUES
        (1, N'Alice', N'Smith', N'alice.smith@example.com',
         N'ccWekhM9/Lb3SqBvl2E7/A==.P97dxzM4rvflKjHLkUHKqaTOziFcAnrZ69MNuuhb+s0=', N'Member'),
        (2, N'Bob', N'Jones', N'bob.jones@example.com',
         N'n1Wjka/jQzQKqp9j3CXbwg==.KJGCYD9ISiNTvPdf+VMrl645vbFrBdr8luxvA1BwehE=', N'Member'),
        (3, N'Carol', N'Williams', N'carol.williams@example.com',
         N'vwER9XobYrGpmiScGucLpg==.WOIWHVBYsbWS7b9ywn5sAV8r6WeIGrbzGT7qr6RzbU4=', N'Member'),
        (4, N'David', N'Miller', N'david.miller@example.com',
         N'bqyA/kryNJqGWC3GLMYQcQ==.bB2gvDdX/59ORm7cnQkFPW3SqG85fh/zd9rlqNF1rRE=', N'Staff'),
        (5, N'test', N'test', N'test@gmail.com',
         N'pIAnxLtvL6cJnHmWfhHklA==.pgmPAUXe3g4IZ/I5u5K9z/Dip0lEk6tEhTpuep2RDoY=', N'Staff'),
        (6, N'test2', N'test2', N'test2@gmail.com',
         N'sSz7dAkCwXcahDaDWS/g9w==.eb15WY5IlQ/Bv5UdAu8r1+3dn4AnAFSPCVfl6mbL+4Y=', N'Member'),
        (7, N'test1', N'test', N'test1@gmail.com',
         N'nyotspJAIQqia07KHfyAvQ==.MYcnAiuP2iesEmePMiEIpjvGsbFSEhAU6LzqZt92X/0=', N'Member');

    SET IDENTITY_INSERT dbo.Users OFF;

    /* ============================================================
       6. Seed current featured catalogue
       ============================================================ */

    SET IDENTITY_INSERT dbo.Books ON;

    INSERT dbo.Books
        (BookID, ISBN, Title, Description, TotalCopies, CopiesAvailable,
         PublicationYear, ConditionSummary, CoverImagePath, SourceType)
    VALUES
        (1, N'9780441172719', N'Dune',
         N'A science fiction novel set in a distant future.',
         4, 4, 1965, N'Good', NULL, N'Library acquisition'),

        (2, N'9780552159845', N'Good Omens',
         N'An apocalyptic comedy by Terry Pratchett and Neil Gaiman.',
         2, 2, 1990, N'Good', NULL, N'Library acquisition'),

        (3, N'9780547928227', N'The Hobbit',
         N'Bilbo Baggins leaves home for an unexpected adventure.',
         5, 5, 1937, N'Good', NULL, N'Library acquisition'),

        (4, N'9780385490818', N'The Handmaid''s Tale',
         N'A speculative fiction novel about life under an authoritarian regime.',
         3, 3, 1985, N'Good', NULL, N'Library acquisition'),

        (5, N'9781421536276', N'One Piece, Volume 1',
         N'One Piece follows Monkey D. Luffy and his crew on a grand adventure.',
         1, 1, 1997, N'Good', NULL, N'Library acquisition'),

        (6, N'9781593070203', N'Berserk, Volume 1',
         N'Guts begins a dark journey through a brutal medieval world.',
         1, 1, 1989, N'Good', NULL, N'Library acquisition'),

        (7, N'9780812517729', N'The Eye of the World',
         N'Rand al''Thor begins an epic journey in Robert Jordan''s fantasy world.',
         1, 1, 1990, N'Good', NULL, N'Library acquisition'),

        (8, N'9780671675622', N'The Men Who Started the American Revolution',
         N'A history of the people and events that began the American Revolution.',
         1, 1, 1988, N'Good', NULL, N'Library acquisition'),

        (9, N'9781638493655', N'Dungeon Crawler Carl, Volume 1',
         N'Carl fights through a deadly dungeon in this science-fiction adventure.',
         1, 1, 2024, N'Good', NULL, N'Library acquisition'),

        (10, N'9781943363339', N'Unsouled',
         N'Lindon begins his journey through Will Wight''s Cradle series.',
         1, 1, 2023, N'Good', NULL, N'Library acquisition');

    SET IDENTITY_INSERT dbo.Books OFF;

    INSERT dbo.Authors (FirstName, LastName)
    VALUES
        (N'Frank', N'Herbert'),
        (N'Terry', N'Pratchett'),
        (N'Neil', N'Gaiman'),
        (N'J. R. R.', N'Tolkien'),
        (N'Margaret', N'Atwood'),
        (N'Eiichiro', N'Oda'),
        (N'Kentaro', N'Miura'),
        (N'Robert', N'Jordan'),
        (N'A. J.', N'Langguth'),
        (N'Matt', N'Dinniman'),
        (N'Will', N'Wight');

    INSERT dbo.Genres (GenreName)
    VALUES
        (N'Fiction'),
        (N'Nonfiction'),
        (N'Science Fiction'),
        (N'Fantasy'),
        (N'Mystery'),
        (N'Biography'),
        (N'History'),
        (N'Romance'),
        (N'Children''s'),
        (N'Comedy'),
        (N'Adventure'),
        (N'Dystopian'),
        (N'Manga'),
        (N'Graphic Novel');

    INSERT dbo.BookAuthors (BookID, AuthorID)
    SELECT v.BookID, a.AuthorID
    FROM
    (
        VALUES
            (1, N'Frank', N'Herbert'),
            (2, N'Terry', N'Pratchett'),
            (2, N'Neil', N'Gaiman'),
            (3, N'J. R. R.', N'Tolkien'),
            (4, N'Margaret', N'Atwood'),
            (5, N'Eiichiro', N'Oda'),
            (6, N'Kentaro', N'Miura'),
            (7, N'Robert', N'Jordan'),
            (8, N'A. J.', N'Langguth'),
            (9, N'Matt', N'Dinniman'),
            (10, N'Will', N'Wight')
    ) AS v(BookID, FirstName, LastName)
    INNER JOIN dbo.Authors AS a
        ON a.FirstName = v.FirstName
       AND a.LastName = v.LastName;

    INSERT dbo.BookGenres (BookID, GenreID)
    SELECT v.BookID, g.GenreID
    FROM
    (
        VALUES
            (1, N'Adventure'),
            (1, N'Science Fiction'),
            (2, N'Fantasy'),
            (2, N'Comedy'),
            (3, N'Fantasy'),
            (3, N'Adventure'),
            (4, N'Fiction'),
            (4, N'Dystopian'),
            (5, N'Adventure'),
            (5, N'Manga'),
            (6, N'Fantasy'),
            (6, N'Manga'),
            (7, N'Fantasy'),
            (7, N'Adventure'),
            (8, N'History'),
            (9, N'Science Fiction'),
            (9, N'Graphic Novel'),
            (10, N'Fantasy'),
            (10, N'Adventure')
    ) AS v(BookID, GenreName)
    INNER JOIN dbo.Genres AS g
        ON g.GenreName = v.GenreName;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;

/* ================================================================
   7. Final verification
   ================================================================ */

SELECT DB_NAME() AS DatabaseName;

SELECT TABLE_NAME
FROM INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = N'dbo'
ORDER BY TABLE_NAME;

SELECT COUNT(*) AS UserCount FROM dbo.Users;
SELECT COUNT(*) AS BookCount FROM dbo.Books;
SELECT COUNT(*) AS ReservationCount FROM dbo.Reservations;
SELECT COUNT(*) AS FulfillmentTaskCount FROM dbo.FulfillmentTasks;
SELECT COUNT(*) AS ReturnTaskCount FROM dbo.ReturnTasks;
SELECT COUNT(*) AS NotificationCount FROM dbo.Notifications;
SELECT COUNT(*) AS DonationCount FROM dbo.BookDonations;

/* Verify that intentionally removed denormalized columns do not exist. */
SELECT TABLE_NAME, COLUMN_NAME
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = N'dbo'
  AND (
        (TABLE_NAME = N'FulfillmentTasks' AND COLUMN_NAME IN (N'UserID', N'BookID', N'BookTitle', N'MemberName'))
     OR (TABLE_NAME = N'ReturnTasks' AND COLUMN_NAME = N'BookTitle')
     OR (TABLE_NAME = N'ReturnActions' AND COLUMN_NAME IN (N'FoundBookTitle', N'SupportTicketDescription'))
     OR (TABLE_NAME = N'SupportTickets' AND COLUMN_NAME = N'BookID')
     OR (TABLE_NAME = N'BookDonations' AND COLUMN_NAME = N'Status')
      );

SELECT BookID, Title, ISBN, TotalCopies, CopiesAvailable
FROM dbo.Books
ORDER BY BookID;

PRINT 'Pocket Librarian fresh database setup completed successfully.';
GO

/* Restore normal execution if this session previously entered NOEXEC mode. */
SET NOEXEC OFF;
GO
