using DigitalGardrop.Web.Data;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Services;

public static class SqliteIdentityUpgrade
{
    public static void Apply(ApplicationDbContext db)
    {
        if (!db.Database.IsSqlite())
            return;

        db.Database.OpenConnection();

        try
        {
            var connection =
                (SqliteConnection)db.Database.GetDbConnection();

            var columns = new HashSet<string>();

            using (var command = connection.CreateCommand())
            {
                command.CommandText = "PRAGMA table_info('Users');";

                using var reader = command.ExecuteReader();

                while (reader.Read())
                    columns.Add(reader.GetString(1));
            }

            string[] identityColumns =
            {
                "UserName", "NormalizedUserName",
                "NormalizedEmail", "SecurityStamp",
                "ConcurrencyStamp", "EmailConfirmed",
                "PhoneNumber", "PhoneNumberConfirmed",
                "TwoFactorEnabled", "LockoutEnd",
                "LockoutEnabled", "AccessFailedCount"
            };

            string[] identityTables =
            {
                "AspNetRoles", "AspNetUserRoles",
                "AspNetUserClaims", "AspNetRoleClaims",
                "AspNetUserLogins", "AspNetUserTokens"
            };

            var tables = new HashSet<string>();

            using (var command = connection.CreateCommand())
            {
                command.CommandText =
                    "SELECT name FROM sqlite_master WHERE type='table';";

                using var reader = command.ExecuteReader();

                while (reader.Read())
                    tables.Add(reader.GetString(0));
            }

            // Identity zaten kuruluysa tekrar islem yapma.
            if (identityColumns.All(columns.Contains) &&
                identityTables.All(tables.Contains))
                return;

            // Kismen guncellenmis veya beklenmeyen semayi engelle.
            if (identityColumns.Any(columns.Contains) ||
                identityTables.Any(tables.Contains))
            {
                throw new InvalidOperationException(
                    "SQLite Identity semasi eksik veya uyumsuz.");
            }

            if (!new[] { "Id", "DisplayName", "Email",
                         "Role", "ProfileImageUrl" }
                    .All(columns.Contains) ||
                !tables.Contains("Categories") ||
                !tables.Contains("ClothingItems"))
            {
                throw new InvalidOperationException(
                    "Eski SQLite semasi taninamadi.");
            }

            // Gecis oncesinde otomatik yedek al.
            var backupPath = connection.DataSource +
                ".identity-backup-" +
                Guid.NewGuid().ToString("N") + ".db";

            using (var backup = new SqliteConnection(
                new SqliteConnectionStringBuilder
                {
                    DataSource = backupPath
                }.ToString()))
            {
                backup.Open();
                connection.BackupDatabase(backup);
            }

            using var transaction = connection.BeginTransaction();

            void Execute(string sql)
            {
                using var command = connection.CreateCommand();
                command.Transaction = transaction;
                command.CommandText = sql;
                command.ExecuteNonQuery();
            }

            // Daha eski surumlerde PasswordHash bulunmayabilir.
            if (!columns.Contains("PasswordHash"))
            {
                Execute(
                    "ALTER TABLE Users ADD COLUMN PasswordHash TEXT NULL;");
            }

            Execute("""
                ALTER TABLE Users ADD COLUMN UserName TEXT NULL;
                ALTER TABLE Users ADD COLUMN NormalizedUserName TEXT NULL;
                ALTER TABLE Users ADD COLUMN NormalizedEmail TEXT NULL;
                ALTER TABLE Users ADD COLUMN SecurityStamp TEXT NULL;
                ALTER TABLE Users ADD COLUMN ConcurrencyStamp TEXT NULL;
                ALTER TABLE Users ADD COLUMN EmailConfirmed INTEGER NOT NULL DEFAULT 0;
                ALTER TABLE Users ADD COLUMN PhoneNumber TEXT NULL;
                ALTER TABLE Users ADD COLUMN PhoneNumberConfirmed INTEGER NOT NULL DEFAULT 0;
                ALTER TABLE Users ADD COLUMN TwoFactorEnabled INTEGER NOT NULL DEFAULT 0;
                ALTER TABLE Users ADD COLUMN LockoutEnd TEXT NULL;
                ALTER TABLE Users ADD COLUMN LockoutEnabled INTEGER NOT NULL DEFAULT 1;
                ALTER TABLE Users ADD COLUMN AccessFailedCount INTEGER NOT NULL DEFAULT 0;
                """);

            // IDENTITY TABLOLARI
            Execute("""
                CREATE TABLE AspNetRoles (
                    Id INTEGER PRIMARY KEY AUTOINCREMENT,
                    Name TEXT,
                    NormalizedName TEXT,
                    ConcurrencyStamp TEXT
                );

                CREATE TABLE AspNetUserRoles (
                    UserId INTEGER NOT NULL,
                    RoleId INTEGER NOT NULL,
                    PRIMARY KEY (UserId, RoleId),
                    FOREIGN KEY (UserId) REFERENCES Users(Id) ON DELETE CASCADE,
                    FOREIGN KEY (RoleId) REFERENCES AspNetRoles(Id) ON DELETE CASCADE
                );

                CREATE TABLE AspNetUserClaims (
                    Id INTEGER PRIMARY KEY AUTOINCREMENT,
                    UserId INTEGER NOT NULL,
                    ClaimType TEXT,
                    ClaimValue TEXT,
                    FOREIGN KEY (UserId) REFERENCES Users(Id) ON DELETE CASCADE
                );

                CREATE TABLE AspNetRoleClaims (
                    Id INTEGER PRIMARY KEY AUTOINCREMENT,
                    RoleId INTEGER NOT NULL,
                    ClaimType TEXT,
                    ClaimValue TEXT,
                    FOREIGN KEY (RoleId) REFERENCES AspNetRoles(Id) ON DELETE CASCADE
                );

                CREATE TABLE AspNetUserLogins (
                    LoginProvider TEXT NOT NULL,
                    ProviderKey TEXT NOT NULL,
                    ProviderDisplayName TEXT,
                    UserId INTEGER NOT NULL,
                    PRIMARY KEY (LoginProvider, ProviderKey),
                    FOREIGN KEY (UserId) REFERENCES Users(Id) ON DELETE CASCADE
                );

                CREATE TABLE AspNetUserTokens (
                    UserId INTEGER NOT NULL,
                    LoginProvider TEXT NOT NULL,
                    Name TEXT NOT NULL,
                    Value TEXT,
                    PRIMARY KEY (UserId, LoginProvider, Name),
                    FOREIGN KEY (UserId) REFERENCES Users(Id) ON DELETE CASCADE
                );
                """);

            // IDENTITY ROLLERI
            Execute("""
                INSERT INTO AspNetRoles
                    (Name, NormalizedName, ConcurrencyStamp)
                VALUES
                    ('Admin', 'ADMIN', lower(hex(randomblob(16)))),
                    ('User', 'USER', lower(hex(randomblob(16))));
                """);

            // MEVCUT KULLANICILARI OKU
            var users = new List<(int Id, string Email, string Role)>();

            using (var command = connection.CreateCommand())
            {
                command.Transaction = transaction;
                command.CommandText =
                    "SELECT Id, Email, Role FROM Users;";

                using var reader = command.ExecuteReader();

                while (reader.Read())
                {
                    users.Add((
                        reader.GetInt32(0),
                        reader.GetString(1),
                        reader.GetString(2)
                    ));
                }
            }

            // MEVCUT KULLANICILARI IDENTITY SISTEMINE AKTAR
            foreach (var user in users)
            {
                using var command = connection.CreateCommand();

                command.Transaction = transaction;

                command.CommandText = """
                    UPDATE Users
                    SET UserName = $email,
                        NormalizedUserName = $normalized,
                        NormalizedEmail = $normalized,
                        SecurityStamp = $securityStamp,
                        ConcurrencyStamp = $concurrencyStamp,
                        LockoutEnabled = 1
                    WHERE Id = $id;

                    INSERT INTO AspNetUserRoles (UserId, RoleId)
                    SELECT $id, Id
                    FROM AspNetRoles
                    WHERE NormalizedName = $role;
                    """;

                command.Parameters.AddWithValue("$id", user.Id);
                command.Parameters.AddWithValue("$email", user.Email);

                command.Parameters.AddWithValue(
                    "$normalized",
                    user.Email.Normalize().ToUpperInvariant());

                command.Parameters.AddWithValue(
                    "$securityStamp", Guid.NewGuid().ToString());

                command.Parameters.AddWithValue(
                    "$concurrencyStamp", Guid.NewGuid().ToString());

                command.Parameters.AddWithValue(
                    "$role", user.Role == "Admin" ? "ADMIN" : "USER");

                command.ExecuteNonQuery();
            }

            // IDENTITY INDEXLERI
            Execute("""
                CREATE UNIQUE INDEX UserNameIndex
                    ON Users(NormalizedUserName);

                CREATE INDEX EmailIndex
                    ON Users(NormalizedEmail);

                CREATE UNIQUE INDEX RoleNameIndex
                    ON AspNetRoles(NormalizedName);

                CREATE INDEX IX_AspNetUserRoles_RoleId
                    ON AspNetUserRoles(RoleId);

                CREATE INDEX IX_AspNetUserClaims_UserId
                    ON AspNetUserClaims(UserId);

                CREATE INDEX IX_AspNetRoleClaims_RoleId
                    ON AspNetRoleClaims(RoleId);

                CREATE INDEX IX_AspNetUserLogins_UserId
                    ON AspNetUserLogins(UserId);
                """);

            transaction.Commit();

            Console.WriteLine(
                "SQLite Identity gecisi basarili.");

            Console.WriteLine(
                $"Veritabani yedegi: {backupPath}");
        }
        finally
        {
            db.Database.CloseConnection();
        }
    }
}