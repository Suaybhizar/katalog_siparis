using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace KatalogSiparis.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class OrderItemDiscount : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "DiscountRate",
                table: "OrderItems",
                type: "decimal(5,2)",
                precision: 5,
                scale: 2,
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddColumn<decimal>(
                name: "LineDiscount",
                table: "OrderItems",
                type: "decimal(18,2)",
                precision: 18,
                scale: 2,
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddCheckConstraint(
                name: "CK_OrderItems_DiscountRate",
                table: "OrderItems",
                sql: "[DiscountRate] >= 0 AND [DiscountRate] <= 100");

            migrationBuilder.AddCheckConstraint(
                name: "CK_OrderItems_LineDiscount",
                table: "OrderItems",
                sql: "[LineDiscount] >= 0");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_OrderItems_DiscountRate",
                table: "OrderItems");

            migrationBuilder.DropCheckConstraint(
                name: "CK_OrderItems_LineDiscount",
                table: "OrderItems");

            migrationBuilder.DropColumn(
                name: "DiscountRate",
                table: "OrderItems");

            migrationBuilder.DropColumn(
                name: "LineDiscount",
                table: "OrderItems");
        }
    }
}
