using DigitalGardrop.Web.Data;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using System.Data;
namespace DigitalGardrop.Web.Services;
public static class SqliteSocialUpgrade
{
    public static void Apply(ApplicationDbContext db)
    {
        if (!db.Database.IsSqlite()) return;
        var c = (SqliteConnection)db.Database.GetDbConnection();
        var opened = c.State != ConnectionState.Open;
        if (opened) c.Open();
        try {
            using var check = c.CreateCommand();
            check.CommandText = "SELECT COUNT(*) FROM sqlite_master WHERE type='table' AND name IN ('Posts','Comments','Likes');";
            var count = Convert.ToInt32(check.ExecuteScalar());
            if (count == 3) return;
            if (count != 0) throw new InvalidOperationException("Sosyal sema kismen mevcut; yedek kontrolu gerekli.");
            if (File.Exists(c.DataSource)) {
                var path = Path.GetFullPath(c.DataSource) + ".social-backup-" + Guid.NewGuid().ToString("N") + ".db";
                using var backup = new SqliteConnection(new SqliteConnectionStringBuilder { DataSource = path }.ToString());
                backup.Open(); c.BackupDatabase(backup); Console.WriteLine("SQLite sosyal yedegi: " + path);
            }
            using var tx = c.BeginTransaction(); using var cmd = c.CreateCommand(); cmd.Transaction = tx;
            cmd.CommandText = """
                CREATE TABLE Posts (Id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, UserId INTEGER NOT NULL, OutfitId INTEGER NOT NULL, Text TEXT NOT NULL, IsPublic INTEGER NOT NULL, CreatedAt TEXT NOT NULL, FOREIGN KEY(UserId) REFERENCES Users(Id) ON DELETE RESTRICT, FOREIGN KEY(OutfitId) REFERENCES Outfits(Id) ON DELETE CASCADE);
                CREATE INDEX IX_Posts_UserId ON Posts(UserId);
                CREATE INDEX IX_Posts_OutfitId ON Posts(OutfitId);
                CREATE INDEX IX_Posts_IsPublic_CreatedAt_Id ON Posts(IsPublic,CreatedAt,Id);
                CREATE TABLE Comments (Id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, PostId INTEGER NOT NULL, UserId INTEGER NOT NULL, Text TEXT NOT NULL, CreatedAt TEXT NOT NULL, FOREIGN KEY(PostId) REFERENCES Posts(Id) ON DELETE CASCADE, FOREIGN KEY(UserId) REFERENCES Users(Id) ON DELETE RESTRICT);
                CREATE INDEX IX_Comments_PostId ON Comments(PostId);
                CREATE INDEX IX_Comments_UserId ON Comments(UserId);
                CREATE TABLE Likes (PostId INTEGER NOT NULL, UserId INTEGER NOT NULL, CreatedAt TEXT NOT NULL, PRIMARY KEY(PostId,UserId), FOREIGN KEY(PostId) REFERENCES Posts(Id) ON DELETE CASCADE, FOREIGN KEY(UserId) REFERENCES Users(Id) ON DELETE RESTRICT);
                CREATE INDEX IX_Likes_UserId ON Likes(UserId);
                """;
            cmd.ExecuteNonQuery(); tx.Commit(); Console.WriteLine("SQLite sosyal semasi hazir.");
        } finally { if (opened) c.Close(); }
    }
}
