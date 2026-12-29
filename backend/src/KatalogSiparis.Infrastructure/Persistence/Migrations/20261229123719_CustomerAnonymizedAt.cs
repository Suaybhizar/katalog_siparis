using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace KatalogSiparis.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class CustomerAnonymizedAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "AnonymizedAt",
                table: "Customers",
                type: "datetime2",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "AnonymizedAt",
                table: "Customers");
        }
    }
}
