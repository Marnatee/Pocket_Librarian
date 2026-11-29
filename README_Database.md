# Pocket Librarian database design

This document records the database design shown in `Client/Documentation/Pocket_Librarian_Database.png`.

![Pocket Librarian database diagram](Client/Documentation/Pocket_Librarian_Database.png)

## Tables

| Table | Columns shown in the diagram | Purpose |
| --- | --- | --- |
| `Users` | `UserID` (PK), `FirstName`, `LastName`, `Email`, `PasswordHash`, `Role` | Stores member and staff accounts. |
| `Reservations` | `ReservationID` (PK), `UserID` (FK), `BookID` (FK), `DateReserved`, `DateReturned`, `ReservationStatus` | Stores reservation history and its checkout/return lifecycle. `DateReserved` is the reservation date; there is no checkout timestamp. |
| `Notifications` | `NotificationID` (PK), `UserID` (FK), `Title`, `MessageText`, `CreatedDate`, `IsRead` | Stores member notifications and read status. |
| `Books` | `BookID` (PK), `ISBN`, `Title`, `Description`, `PublicationYear`, `ConditionSummary`, `SourceType`, `TotalCopies`, `CopiesAvailable` | Stores catalogue records and aggregate availability. |
| `BookDonations` | Donation metadata, `VerificationStatus`, `ReviewNotes`, `ApprovedBookID`, `CoverImagePath` | Stores member submissions and the staff review history. |
| `FulfillmentTasks` | Reservation reference, staff assignment, status, timestamps | Tracks staff preparation of a reserved book. Member and book details are derived through the reservation joins. |
| `ReturnTasks` | Reservation/book reference, staff assignment, shelf, status, timestamps | Tracks staff processing of a physical return; the book title is derived from `Books`. |
| `ReturnActions` | Return task, action type, staff, optional found-book reference and shelf | Preserves how staff resolved a return task without duplicating book titles or ticket text. |
| `SupportTickets` | Return-task reference, description, status, resolution details | Preserves return issues requiring follow-up; the associated book is reached through `ReturnTaskID`. |
| `Authors` | `AuthorID` (PK), `FirstName`, `LastName` | Stores author records. |
| `BookAuthors` | `BookID` (PK/FK), `AuthorID` (PK/FK) | Junction table for the many-to-many book/author relationship. |
| `Genres` | `GenreID` (PK), `GenreName` | Stores genre records. |
| `BookGenres` | `BookID` (PK/FK), `GenreID` (PK/FK) | Junction table for the many-to-many book/genre relationship. |

## Relationships

- One Users row can submit many BookDonations; each donation is initially
  Pending Verification.
- An approved donation either creates a new Books row or increases the
  existing book's TotalCopies and CopiesAvailable values.

- One `Users` row can have many `Reservations`; each reservation belongs to one user.
- One `Users` row can have many `Notifications`; each notification belongs to one user.
- One `Books` row can have many `Reservations`; each reservation belongs to one book.
- `Books` and `Authors` have a many-to-many relationship through `BookAuthors`.
- `Books` and `Genres` have a many-to-many relationship through `BookGenres`.
- The primary keys in the junction tables are composite keys made from their two foreign-key columns.

## Book donations

Run the current Pocket Librarian database setup script after the core database
exists. The repository now includes `Database/WorkflowAndInventoryMigration.sql`
as the maintained migration for the reservation, fulfillment, return,
notification, and support-ticket tables. Run that migration before
`Database/FeaturedBooks.sql`. It is idempotent and can be run again safely.

The application does not modify the catalogue when a member submits a
request. Staff approval performs the donation-to-catalogue change in one
database transaction.

Inventory is intentionally tracked at the catalogue-title level:
`Books.TotalCopies` stores the number of copies owned and
`Books.CopiesAvailable` stores the number currently available. Individual
barcodes, shelf locations, and physical-copy statuses are outside the current
project scope.
Curated catalogue covers are static client assets under
`Client/public/featured-books/book-{BookID}.jpg`. The catalogue API returns the
book's `BookID`; the React client constructs the image path from that ID. The
catalogue search and staff catalogue records do not read or write an image path
from `Books`. Member donation submissions may still retain their uploaded cover
path in `BookDonations` while staff review the request.

Run `Database/FeaturedBooks.sql` after the core setup script to add or verify
the ten featured records and their author/genre links.

## Application architecture notes

The React frontend must call the ASP.NET Core API. It must not connect directly to SQL Server. The API's business-logic layer calls the data-access repository, and the repository performs the SQL query.

The local backend exposes two separate checks. `GET /api/health` confirms that ASP.NET Core is responding without calling the business or data-access layers. `GET /api/pipeline/database-status` queries `dbo.Books` and returns the database status. The full `GET /api/pipeline/test` endpoint remains the three-layer pipeline demonstration. If the database is unavailable, the backend-only health check still reports Online and the frontend can show the database as unavailable without crashing. Database connection and command probes use a short three-second timeout.

The backend always runs locally through ASP.NET Core. The database connection may target local SQL Server or Azure SQL. The repository reads `ConnectionStrings:PocketLibrarianDatabase`; an environment variable named `ConnectionStrings__PocketLibrarianDatabase` can override the local development value without changing source code. The connection-status dashboard intentionally masks the server and database names when it displays connection details.

The dashboard also includes a demo-only manual connection form. It sends a supplied connection string to the local API over the running HTTPS connection, tests `dbo.Books`, and keeps a successful manual target in server memory for the current process only. It is not written to source code, browser storage, or the repository. The user must supply the full connection information required by the chosen local or Azure SQL authentication method.

Member notifications are created by the fulfillment transaction when staff marks
a reservation ready for pickup. The migration also creates `dbo.Notifications`
up front; the repository retains a lazy-create fallback for older installations.

The diagnostics page's successful manual connection is held in server memory for
the current process and is now shared by all repositories, not only the pipeline
test repository.
