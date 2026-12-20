using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace DigitalGardrop.Web.Migrations
{
    /// <inheritdoc />
    public partial class AddPrivateTryOnResults : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.CreateTable(
                name: "TryOnResults",
                columns: table => new
                {
                    Id = table.Column<Guid>(type: "uniqueidentifier", nullable: false),
                    UserId = table.Column<int>(type: "int", nullable: false),
                    ClothingItemId = table.Column<int>(type: "int", nullable: true),
                    OutfitId = table.Column<int>(type: "int", nullable: true),
                    Title = table.Column<string>(type: "nvarchar(80)", maxLength: 80, nullable: false),
                    Status = table.Column<string>(type: "nvarchar(16)", maxLength: 16, nullable: false),
                    CreatedAt = table.Column<DateTime>(type: "datetime2", nullable: false),
                    FinishedAt = table.Column<DateTime>(type: "datetime2", nullable: true),
                    Error = table.Column<string>(type: "nvarchar(300)", maxLength: 300, nullable: true),
                    ResultImageUrl = table.Column<string>(type: "nvarchar(120)", maxLength: 120, nullable: true),
                    ResultImage = table.Column<byte[]>(type: "varbinary(max)", nullable: true)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_TryOnResults", x => x.Id);
                    table.CheckConstraint("CK_TryOn_Source", "(ClothingItemId IS NULL AND OutfitId IS NOT NULL) OR (ClothingItemId IS NOT NULL AND OutfitId IS NULL)");
                    table.ForeignKey(
                        name: "FK_TryOnResults_ClothingItems_ClothingItemId",
                        column: x => x.ClothingItemId,
                        principalTable: "ClothingItems",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_TryOnResults_Outfits_OutfitId",
                        column: x => x.OutfitId,
                        principalTable: "Outfits",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Cascade);
                    table.ForeignKey(
                        name: "FK_TryOnResults_Users_UserId",
                        column: x => x.UserId,
                        principalTable: "Users",
                        principalColumn: "Id",
                        onDelete: ReferentialAction.Restrict);
                });

            migrationBuilder.CreateIndex(
                name: "IX_TryOnResults_ClothingItemId",
                table: "TryOnResults",
                column: "ClothingItemId");

            migrationBuilder.CreateIndex(
                name: "IX_TryOnResults_OutfitId",
                table: "TryOnResults",
                column: "OutfitId");

            migrationBuilder.CreateIndex(
                name: "IX_TryOnResults_UserId_CreatedAt",
                table: "TryOnResults",
                columns: new[] { "UserId", "CreatedAt" });
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropTable(
                name: "TryOnResults");
        }
    }
}
