using DigitalGardrop.Web.Data;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using System.Data;

namespace DigitalGardrop.Web.Services;

public static class SqliteStyleConversationUpgrade
{
    public static void Apply(ApplicationDbContext db)
    {
        if (!db.Database.IsSqlite()) return;
        var connection = (SqliteConnection)db.Database.GetDbConnection();
        bool opened = connection.State != ConnectionState.Open;
        if (opened) connection.Open();
        try
        {
            using var command = connection.CreateCommand();
            command.CommandText = "SELECT 1 FROM sqlite_master WHERE type='table' AND name='StyleConversations'";
            if (command.ExecuteScalar() is not null) return;
            if (File.Exists(connection.DataSource))
            {
                var path = Path.GetFullPath(connection.DataSource) + $".chat-backup-{Guid.NewGuid():N}.db";
                using var target = new SqliteConnection(new SqliteConnectionStringBuilder { DataSource = path, Pooling = false }.ToString());
                target.Open();
                connection.BackupDatabase(target);
                Console.WriteLine("Sohbet arşivi öncesi SQLite yedeği: " + path);
            }
            using var tx = connection.BeginTransaction();
            command.Transaction = tx;
            command.CommandText = """
                CREATE TABLE StyleConversations (
                    Id TEXT NOT NULL PRIMARY KEY,
                    UserId INTEGER NOT NULL, Title TEXT NOT NULL,
                    CreatedAt TEXT NOT NULL, UpdatedAt TEXT NOT NULL,
                    Revision INTEGER NOT NULL, ExchangesJson TEXT NOT NULL,
                    FOREIGN KEY(UserId) REFERENCES Users(Id) ON DELETE CASCADE);
                CREATE INDEX IX_StyleConversations_UserId_UpdatedAt ON StyleConversations(UserId, UpdatedAt);
                """;
            command.ExecuteNonQuery();
            tx.Commit();
        }
        finally { if (opened) connection.Close(); }
    }
}
