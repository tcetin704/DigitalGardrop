using DigitalGardrop.Web.Data;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace DigitalGardrop.Web.Services;

// Mevcut Mac veritabani EnsureCreated ile yonetiliyor. EnsureCreated eski
// tablolari guncellemedigi icin bu ek sema gecisi Identity sonrasinda calisir.
public static class SqliteOutfitUpgrade
{
    public static void Apply(ApplicationDbContext db)
    {
        if (!db.Database.IsSqlite()) return;
        var connection = (SqliteConnection)db.Database.GetDbConnection();
        bool openedHere = connection.State != ConnectionState.Open;
        if (openedHere) connection.Open();
        try
        {
            using var check = connection.CreateCommand();
            check.CommandText = "SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name IN ('Outfits','OutfitItems');";
            var count = Convert.ToInt32(check.ExecuteScalar());
            if (count == 2) return;
            if (count != 0) throw new InvalidOperationException("Kombin şeması kısmen mevcut; yedek ve şema kontrolü gerekli.");

            var source = connection.DataSource;
            if (!string.IsNullOrWhiteSpace(source) && File.Exists(source))
            {
                var backupPath = Path.GetFullPath(source) + ".outfits-backup-" + Guid.NewGuid().ToString("N") + ".db";
                using var backup = new SqliteConnection(new SqliteConnectionStringBuilder { DataSource = backupPath }.ToString());
                backup.Open();
                connection.BackupDatabase(backup);
                Console.WriteLine("SQLite kombin yedeği: " + backupPath);
            }
            using var tx = connection.BeginTransaction();
            using var cmd = connection.CreateCommand();
            cmd.Transaction = tx;
            cmd.CommandText = """
                CREATE TABLE "Outfits" (
                    "Id" INTEGER NOT NULL CONSTRAINT "PK_Outfits" PRIMARY KEY AUTOINCREMENT,
                    "UserId" INTEGER NOT NULL,
                    "Name" TEXT NOT NULL,
                    "Description" TEXT NULL,
                    "CreatedAt" TEXT NOT NULL,
                    CONSTRAINT "FK_Outfits_Users_UserId" FOREIGN KEY ("UserId") REFERENCES "Users" ("Id") ON DELETE RESTRICT
                );
                CREATE INDEX "IX_Outfits_UserId" ON "Outfits" ("UserId");
                CREATE TABLE "OutfitItems" (
                    "OutfitId" INTEGER NOT NULL,
                    "ClothingItemId" INTEGER NOT NULL,
                    "Position" INTEGER NOT NULL,
                    CONSTRAINT "PK_OutfitItems" PRIMARY KEY ("OutfitId", "ClothingItemId"),
                    CONSTRAINT "FK_OutfitItems_Outfits_OutfitId" FOREIGN KEY ("OutfitId") REFERENCES "Outfits" ("Id") ON DELETE CASCADE,
                    CONSTRAINT "FK_OutfitItems_ClothingItems_ClothingItemId" FOREIGN KEY ("ClothingItemId") REFERENCES "ClothingItems" ("Id") ON DELETE CASCADE
                );
                CREATE INDEX "IX_OutfitItems_ClothingItemId" ON "OutfitItems" ("ClothingItemId");
                """;
            cmd.ExecuteNonQuery();
            tx.Commit();
            Console.WriteLine("SQLite kombin şeması hazır.");
        }
        finally { if (openedHere) connection.Close(); }
    }
}
