using SkiaSharp;

namespace DigitalGardrop.Web.Services;

// Coordinates in ten-thousandths of the upright front photo, not biometric identifiers.
public sealed record TryOnFaceArea(int X, int Y, int Width, int Height)
{
    public bool IsValid =>
        X >= 0 && Y >= 0 && Width is >= 200 and <= 8000 && Height is >= 200 and <= 6500 &&
        X <= 10000 - Width && Y <= 10000 - Height;
}

public static class TryOnFaceMask
{
    /// <summary>Create a matching PNG source and alpha mask. Opaque head area is protected;
    /// transparent remainder is editable. The image provider treats the mask as guidance.</summary>
    public static (byte[] Source, byte[] Mask) Build(byte[] front, TryOnFaceArea area)
    {
        if (!area.IsValid) throw new TryOnException("Korunacak yüz alanı geçersiz. Profilini güncelle.");
        using var image = SKBitmap.Decode(front);
        if (image is null || image.Width <= 0 || image.Height <= 0 || (long)image.Width * image.Height > 16_000_000)
            throw new TryOnException("Ön profil fotoğrafı okunamadı.");
        using var source = image.Encode(SKEncodedImageFormat.Png, 100);
        using var mask = new SKBitmap(image.Width, image.Height, SKColorType.Rgba8888, SKAlphaType.Premul);
        using (var canvas = new SKCanvas(mask))
        {
            canvas.Clear(SKColors.Transparent);
            using var paint = new SKPaint { Color = SKColors.White, IsAntialias = false };
            canvas.DrawRect(new SKRect(
                (float)area.X / 10000 * image.Width,
                (float)area.Y / 10000 * image.Height,
                (float)(area.X + area.Width) / 10000 * image.Width,
                (float)(area.Y + area.Height) / 10000 * image.Height), paint);
        }
        using var encoded = mask.Encode(SKEncodedImageFormat.Png, 100);
        if (source is null || encoded is null)
            throw new TryOnException("Yüz koruma maskesi hazırlanamadı.");
        return (source.ToArray(), encoded.ToArray());
    }
}
