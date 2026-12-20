using DigitalGardrop.Web.Data;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace DigitalGardrop.Web.Services;

public static class SqliteTryOnUpgrade
{
    public static void Apply(ApplicationDbContext db)
    {
        if (!db.Database.IsSqlite()) return;
        var connection = (SqliteConnection)db.Database.GetDbConnection();
        var opened = connection.State != ConnectionState.Open;
        if (opened) connection.Open();
        try
        {
            using var command = connection.CreateCommand();
            command.CommandText = "SELECT 1 FROM sqlite_master WHERE type='table' AND name='TryOnResults'";
            if (command.ExecuteScalar() is not null) return;
            if (File.Exists(connection.DataSource))
            {
                var path = Path.GetFullPath(connection.DataSource) + $".tryon-backup-{Guid.NewGuid():N}.db";
                using var target = new SqliteConnection(new SqliteConnectionStringBuilder {DataSource = path, Pooling = false}.ToString());
                target.Open();
                connection.BackupDatabase(target);
                Console.WriteLine("Sanal deneme öncesi SQLite yedeği: " + path);
            }
            using var tx = connection.BeginTransaction();
            command.Transaction = tx;
            command.CommandText = """
                CREATE TABLE TryOnResults (
                    Id TEXT NOT NULL PRIMARY KEY, UserId INTEGER NOT NULL,
                    ClothingItemId INTEGER NULL, OutfitId INTEGER NULL, Title TEXT NOT NULL,
                    Status TEXT NOT NULL, CreatedAt TEXT NOT NULL, FinishedAt TEXT NULL,
                    Error TEXT NULL, ResultImageUrl TEXT NULL, ResultImage BLOB NULL,
                    CONSTRAINT CK_TryOn_Source CHECK ((ClothingItemId IS NULL AND OutfitId IS NOT NULL) OR (ClothingItemId IS NOT NULL AND OutfitId IS NULL)),
                    FOREIGN KEY(UserId) REFERENCES Users(Id) ON DELETE RESTRICT,
                    FOREIGN KEY(ClothingItemId) REFERENCES ClothingItems(Id) ON DELETE CASCADE,
                    FOREIGN KEY(OutfitId) REFERENCES Outfits(Id) ON DELETE CASCADE);
                CREATE INDEX IX_TryOnResults_ClothingItemId ON TryOnResults(ClothingItemId);
                CREATE INDEX IX_TryOnResults_OutfitId ON TryOnResults(OutfitId);
                CREATE INDEX IX_TryOnResults_UserId_CreatedAt ON TryOnResults(UserId, CreatedAt);
                """;
            command.ExecuteNonQuery();
            tx.Commit();
        }
        finally { if (opened) connection.Close(); }
    }
}
