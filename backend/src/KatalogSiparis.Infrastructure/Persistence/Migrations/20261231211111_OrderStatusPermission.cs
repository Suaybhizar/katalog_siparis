using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace KatalogSiparis.Infrastructure.Persistence.Migrations
{
    /// <inheritdoc />
    public partial class OrderStatusPermission : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "OrderStatusGrantedAt",
                table: "Users",
                type: "datetime2",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "OrderStatusGrantedByUserId",
                table: "Users",
                type: "int",
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "AuthorizedByUserId",
                table: "OrderStatusHistory",
                type: "int",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_Users_OrderStatusGrantedByUserId",
                table: "Users",
                column: "OrderStatusGrantedByUserId");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Users_OrderStatusGrant",
                table: "Users",
                sql: "([OrderStatusGrantedByUserId] IS NULL AND [OrderStatusGrantedAt] IS NULL) OR ([OrderStatusGrantedByUserId] IS NOT NULL AND [OrderStatusGrantedAt] IS NOT NULL)");

            migrationBuilder.AddCheckConstraint(
                name: "CK_Users_OrderStatusGrantRole",
                table: "Users",
                sql: "[OrderStatusGrantedByUserId] IS NULL OR [Role] IN (N'Staff', N'SalesRep')");

            migrationBuilder.CreateIndex(
                name: "IX_OrderStatusHistory_AuthorizedByUserId",
                table: "OrderStatusHistory",
                column: "AuthorizedByUserId");

            migrationBuilder.AddForeignKey(
                name: "FK_OrderStatusHistory_Users_AuthorizedByUserId",
                table: "OrderStatusHistory",
                column: "AuthorizedByUserId",
                principalTable: "Users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_Users_Users_OrderStatusGrantedByUserId",
                table: "Users",
                column: "OrderStatusGrantedByUserId",
                principalTable: "Users",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_OrderStatusHistory_Users_AuthorizedByUserId",
                table: "OrderStatusHistory");

            migrationBuilder.DropForeignKey(
                name: "FK_Users_Users_OrderStatusGrantedByUserId",
                table: "Users");

            migrationBuilder.DropIndex(
                name: "IX_Users_OrderStatusGrantedByUserId",
                table: "Users");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Users_OrderStatusGrant",
                table: "Users");

            migrationBuilder.DropCheckConstraint(
                name: "CK_Users_OrderStatusGrantRole",
                table: "Users");

            migrationBuilder.DropIndex(
                name: "IX_OrderStatusHistory_AuthorizedByUserId",
                table: "OrderStatusHistory");

            migrationBuilder.DropColumn(
                name: "OrderStatusGrantedAt",
                table: "Users");

            migrationBuilder.DropColumn(
                name: "OrderStatusGrantedByUserId",
                table: "Users");

            migrationBuilder.DropColumn(
                name: "AuthorizedByUserId",
                table: "OrderStatusHistory");
        }
    }
}
