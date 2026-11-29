namespace Pocket_Librarian.BLL.Models
{

    public class FulfillmentTask
    {

        public int FulfillmentTaskId { get; set; }

        public int ReservationId { get; set; }

        // Derived from the related reservation when the task is read.
        public int UserId { get; set; }

        // Derived from the related reservation when the task is read.
        public int BookId { get; set; }

        public int? AssignedStaffId { get; set; }

        // Derived from Books when the task is read.
        public string BookTitle { get; set; } = string.Empty;

        // Derived from Users when the task is read.
        public string MemberName { get; set; } = string.Empty;

        public string Status { get; set; } = "Pending";

        public DateTime DateCreated { get; set; } = DateTime.UtcNow;

        public DateTime? DateAssigned { get; set; }

        public DateTime? DateFulfilled { get; set; }
    }
}
