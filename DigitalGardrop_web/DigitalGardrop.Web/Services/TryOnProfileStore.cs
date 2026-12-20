using System.Security.Cryptography;
using System.Text.Json;
using Microsoft.AspNetCore.DataProtection;

namespace DigitalGardrop.Web.Services;

public sealed record TryOnProfile(
    int UserId,
    byte[] Front,
    byte[] Side,
    byte[] Back,
    int HeightCm,
    int ChestCm,
    int WaistCm,
    int HipCm,
    DateTime UpdatedAt,
    byte[]? Face = null, TryOnFaceArea? FaceArea = null);

/// <summary>
/// Hassas profil fotoğraflarını ve ölçüleri wwwroot dışında şifreli saklar.
/// </summary>
public sealed class TryOnProfileStore(
    IWebHostEnvironment environment,
    IDataProtectionProvider protection)
{
    private string PathFor(int userId) =>
        Path.Combine(
            environment.ContentRootPath,
            "App_Data",
            "TryOnProfiles",
            $"{userId}.profile");

    public async Task SaveAsync(TryOnProfile profile, CancellationToken ct)
    {
        var protector = protection.CreateProtector(
            "DigitalGardrop.TryOnProfile.v1",
            profile.UserId.ToString());

        byte[] encrypted = protector.Protect(
            JsonSerializer.SerializeToUtf8Bytes(profile));

        var path = PathFor(profile.UserId);
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);

        var temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";

        try
        {
            await using (var output = new FileStream(
                temporary,
                FileMode.CreateNew,
                FileAccess.Write,
                FileShare.None))
            {
                await output.WriteAsync(encrypted.AsMemory(), ct);
            }

            File.Move(temporary, path, overwrite: true);
        }
        finally
        {
            if (File.Exists(temporary))
            {
                File.Delete(temporary);
            }
        }
    }

    public async Task<TryOnProfile?> GetAsync(int userId, CancellationToken ct)
    {
        var path = PathFor(userId);

        if (!File.Exists(path))
        {
            return null;
        }

        try
        {
            byte[] encrypted = await File.ReadAllBytesAsync(path, ct);

            var protector = protection.CreateProtector(
                "DigitalGardrop.TryOnProfile.v1",
                userId.ToString());

            byte[] json = protector.Unprotect(encrypted);
            var profile = JsonSerializer.Deserialize<TryOnProfile>(json);

            return profile?.UserId == userId ? profile : null;
        }
        catch (Exception ex) when (
            ex is CryptographicException or JsonException or IOException)
        {
            throw new TryOnException(
                "Kişisel deneme profilin okunamadı. Profili yeniden kaydet.");
        }
    }

    public void Delete(int userId)
    {
        var path = PathFor(userId);

        if (File.Exists(path))
        {
            File.Delete(path);
        }
    }
}