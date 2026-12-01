/*
    Pocket Librarian - Reset Workflow Data

    PURPOSE
    -------
    Returns an existing Pocket-Librarian-DB to a clean testing state while
    preserving the existing users, password hashes, books, cover-image paths,
    authors, genres, and book relationships.

    DELETES
    -------
    * Reservations
    * Fulfillment tasks
    * Return tasks
    * Return actions
    * Support tickets
    * Notifications
    * Book donations
    * An older dbo.Donations table, if one exists

    ALSO RESETS
    -----------
    * Books.CopiesAvailable is restored to Books.TotalCopies.
    * Identity counters for deleted workflow tables are reset.

    DOES NOT DELETE
    ---------------
    * Users or their passwords
    * Books or their cover-image paths
    * Authors, genres, or book-author/book-genre relationships
    * The database itself

    IMPORTANT
    ---------
    This is intentionally destructive to workflow/history data. Make sure
    nobody is using the application while this script is running.
*/

USE [master];
GO

IF DB_ID(N'Pocket-Librarian-DB') IS NULL
BEGIN
    RAISERROR(
        'Pocket-Librarian-DB does not exist. Nothing was reset.',
        16,
        1
    );
    RETURN;
END;

USE [Pocket-Librarian-DB];
GO

SET XACT_ABORT ON;
SET NOCOUNT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    /* Delete child records before the tasks and reservations they reference. */
    IF OBJECT_ID(N'dbo.ReturnActions', N'U') IS NOT NULL
        DELETE FROM dbo.ReturnActions;

    IF OBJECT_ID(N'dbo.SupportTickets', N'U') IS NOT NULL
        DELETE FROM dbo.SupportTickets;

    IF OBJECT_ID(N'dbo.FulfillmentTasks', N'U') IS NOT NULL
        DELETE FROM dbo.FulfillmentTasks;

    IF OBJECT_ID(N'dbo.ReturnTasks', N'U') IS NOT NULL
        DELETE FROM dbo.ReturnTasks;

    IF OBJECT_ID(N'dbo.Notifications', N'U') IS NOT NULL
        DELETE FROM dbo.Notifications;

    IF OBJECT_ID(N'dbo.BookDonations', N'U') IS NOT NULL
        DELETE FROM dbo.BookDonations;

    /* Supports older project versions that used dbo.Donations. */
    IF OBJECT_ID(N'dbo.Donations', N'U') IS NOT NULL
        DELETE FROM dbo.Donations;

    IF OBJECT_ID(N'dbo.Reservations', N'U') IS NOT NULL
        DELETE FROM dbo.Reservations;

    /* Restore the fresh-install inventory state without touching book data. */
    IF OBJECT_ID(N'dbo.Books', N'U') IS NOT NULL
        UPDATE dbo.Books
        SET CopiesAvailable = TotalCopies;

    /* Make the next newly-created workflow record start at ID 1. */
    IF OBJECT_ID(N'dbo.Reservations', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.Reservations', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.FulfillmentTasks', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.FulfillmentTasks', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.ReturnTasks', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.ReturnTasks', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.ReturnActions', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.ReturnActions', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.SupportTickets', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.SupportTickets', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.Notifications', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.Notifications', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.BookDonations', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.BookDonations', RESEED, 0) WITH NO_INFOMSGS;

    IF OBJECT_ID(N'dbo.Donations', N'U') IS NOT NULL
        DBCC CHECKIDENT (N'dbo.Donations', RESEED, 0) WITH NO_INFOMSGS;

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0
        ROLLBACK TRANSACTION;

    THROW;
END CATCH;
GO

/* Verification: users/books remain; workflow counts should be zero. */
SELECT
    (SELECT COUNT(*) FROM dbo.Users) AS UserCount,
    (SELECT COUNT(*) FROM dbo.Books) AS BookCount,
    (SELECT COUNT(*) FROM dbo.Reservations) AS ReservationCount,
    (SELECT COUNT(*) FROM dbo.FulfillmentTasks) AS FulfillmentTaskCount,
    (SELECT COUNT(*) FROM dbo.ReturnTasks) AS ReturnTaskCount,
    (SELECT COUNT(*) FROM dbo.Notifications) AS NotificationCount,
    (SELECT COUNT(*) FROM dbo.BookDonations) AS BookDonationCount;

SELECT
    BookID,
    Title,
    TotalCopies,
    CopiesAvailable
FROM dbo.Books
ORDER BY BookID;

/* ================================================================
   Full table contents after the reset
   Empty workflow tables will return empty result sets.
   ================================================================ */

SELECT * FROM dbo.Users ORDER BY UserID;
SELECT * FROM dbo.Authors ORDER BY AuthorID;
SELECT * FROM dbo.Genres ORDER BY GenreID;
SELECT * FROM dbo.Books ORDER BY BookID;
SELECT * FROM dbo.BookAuthors ORDER BY BookID, AuthorID;
SELECT * FROM dbo.BookGenres ORDER BY BookID, GenreID;
SELECT * FROM dbo.Reservations ORDER BY ReservationID;
SELECT * FROM dbo.Notifications ORDER BY NotificationID;
SELECT * FROM dbo.FulfillmentTasks ORDER BY FulfillmentTaskID;
SELECT * FROM dbo.ReturnTasks ORDER BY ReturnTaskID;
SELECT * FROM dbo.ReturnActions ORDER BY ReturnActionID;
SELECT * FROM dbo.SupportTickets ORDER BY SupportTicketID;
SELECT * FROM dbo.BookDonations ORDER BY DonationID;

/* Supports older project versions that used dbo.Donations. */
IF OBJECT_ID(N'dbo.Donations', N'U') IS NOT NULL
    SELECT * FROM dbo.Donations ORDER BY DonationID;
