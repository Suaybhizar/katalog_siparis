using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace KatalogSiparis.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class OrderStatusConstraints : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddCheckConstraint(
                name: "CK_OrderStatusHistory_FromStatus",
                table: "OrderStatusHistory",
                sql: "[FromStatus] IS NULL OR ([FromStatus] IN (N'Draft', N'Submitted', N'Approved', N'Preparing', N'Shipped', N'Delivered', N'Cancelled') AND [FromStatus] <> [ToStatus])");

            migrationBuilder.AddCheckConstraint(
                name: "CK_OrderStatusHistory_ToStatus",
                table: "OrderStatusHistory",
                sql: "[ToStatus] IN (N'Draft', N'Submitted', N'Approved', N'Preparing', N'Shipped', N'Delivered', N'Cancelled')");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Orders_Status",
                table: "Orders",
                sql: "[Status] IN (N'Draft', N'Submitted', N'Approved', N'Preparing', N'Shipped', N'Delivered', N'Cancelled')");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_OrderStatusHistory_FromStatus",
                table: "OrderStatusHistory");

            migrationBuilder.DropCheckConstraint(
                name: "CK_OrderStatusHistory_ToStatus",
                table: "OrderStatusHistory");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Orders_Status",
                table: "Orders");
        }
    }
}
