using System.Text.RegularExpressions;
using SkiaSharp;

namespace DigitalGardrop.Web.Services;

public sealed class TryOnException(string reason) : Exception(reason);

public static class TryOnImages
{
    public const int Limit = 5 * 1024 * 1024;
    public const int MaxPieces = 10;
    private const string Invalid = "Geçerli bir JPG, PNG veya WebP fotoğrafı seç. En fazla 5 MB ve 16 megapiksel kabul edilir.";

    // DB'den gelen bir URL, sunucuya ağ isteği yaptırmamalı veya başka bir kullanıcıya erişmemeli.
    public static string? Resolve(string? url, int owner, IWebHostEnvironment env, out string? reason)
    {
        reason = null;
        var prefix = $"/uploads/clothing/{owner}/";
        if (string.IsNullOrWhiteSpace(url))
        {
            reason = "Fotoğraf eklenmemiş.";
            return null;
        }
        if (!url.StartsWith(prefix, StringComparison.Ordinal))
        {
            reason = "Gardıroptan kendi fotoğrafını yükle (harici adres veya başka kullanıcı görseli kullanılamaz).";
            return null;
        }
        var file = url[prefix.Length..];
        if (!Regex.IsMatch(file, @"\A[0-9a-zA-Z_-]{1,120}\.(?i:jpg|jpeg|png|webp)\z"))
        {
            reason = "JPG, PNG veya WebP fotoğrafını yeniden yükle.";
            return null;
        }
        try
        {
            var path = env.WebRootPath;
            foreach (var segment in new[] { "uploads", "clothing", owner.ToString(), file })
            {
                path = Path.Combine(path, segment);
                if (!Path.Exists(path) || (File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
                {
                    reason = "Fotoğraf dosyası bulunamadı veya erişilemiyor. Gardıroptan yeniden yükle.";
                    return null;
                }
            }
            if (!File.Exists(path))
            {
                reason = "Fotoğraf dosyası bulunamadı.";
                return null;
            }
            if (new FileInfo(path).Length is <= 0 or > Limit)
            {
                reason = "Fotoğraf boş veya 5 MB sınırını aşıyor.";
                return null;
            }
            return path;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            reason = "Fotoğraf okunamıyor. Gardıroptan yeniden yükle.";
            return null;
        }
    }

    public static async Task<byte[]> ReadAsync(Stream source, CancellationToken ct, int maxEdge = 1536, int jpegQuality = 88)
    {
        using var stream = new MemoryStream();
        var buffer = new byte[64 * 1024];
        int count;
        while ((count = await source.ReadAsync(buffer, ct)) > 0)
        {
            if (stream.Length + count > Limit) throw new TryOnException(Invalid);
            stream.Write(buffer, 0, count);
        }
        return Normalize(stream.ToArray(), maxEdge, jpegQuality);
    }

    // İmza, çözünürlük ve gerçek piksel çözme kontrolü. EXIF yönünü uygula,
    // konum/cihaz bilgilerini taşımayan yeni bir JPEG üret.
    public static byte[] Normalize(byte[] source, int maxEdge = 1536, int jpegQuality = 88)
    {
        using var data = SKData.CreateCopy(source);
        using var codec = SKCodec.Create(data);
        if (codec is null || codec.EncodedFormat is not (SKEncodedImageFormat.Jpeg or SKEncodedImageFormat.Png or SKEncodedImageFormat.Webp))
            throw new TryOnException(Invalid);
        var w = codec.Info.Width;
        var h = codec.Info.Height;
        if (w is <= 0 or > 8192 || h is <= 0 or > 8192 || (long)w * h > 16_000_000)
            throw new TryOnException(Invalid);
        using var pixels = new SKBitmap(w, h);
        if (codec.GetPixels(pixels.Info, pixels.GetPixels()) != SKCodecResult.Success)
            throw new TryOnException(Invalid);
        int origin = (int)codec.EncodedOrigin;
        var scale = Math.Min(1f, (float)Math.Clamp(maxEdge, 1024, 2048) / Math.Max(w, h));
        using var canvasImage = new SKBitmap(Math.Max(1,(int)((origin >= 5 ? h : w) * scale)),
            Math.Max(1,(int)((origin >= 5 ? w : h) * scale)));
        using (var canvas = new SKCanvas(canvasImage))
        {
            canvas.Clear(SKColors.White);
            canvas.Translate(canvasImage.Width / 2f, canvasImage.Height / 2f);
            canvas.Scale(scale, scale);
            canvas.RotateDegrees(origin switch { 3 or 4 => 180, 5 or 6 => 90, 7 or 8 => -90, _ => 0 });
            if (origin is 2 or 4) canvas.Scale(-1, 1);
            if (origin is 5 or 7) canvas.Scale(1, -1);
            using var image = SKImage.FromBitmap(pixels);
            canvas.DrawImage(image, -w / 2f, -h / 2f, new SKSamplingOptions(SKFilterMode.Linear));
        }
        using var jpeg = canvasImage.Encode(SKEncodedImageFormat.Jpeg, Math.Clamp(jpegQuality, 80, 96));
        if (jpeg is null) throw new TryOnException(Invalid);
        if (jpeg.Size <= Limit) return jpeg.ToArray();
        using var fallback = canvasImage.Encode(SKEncodedImageFormat.Jpeg, 85);
        if (fallback is null || fallback.Size > Limit) throw new TryOnException(Invalid);
        return fallback.ToArray();
    }

    // Product cards receive an identical 1024px square image and a neutral background.
    public static byte[] NormalizeClothing(byte[] source)
    {
        var clean = Normalize(source);
        using var data = SKData.CreateCopy(clean);
        using var image = SKImage.FromEncodedData(data) ?? throw new TryOnException(Invalid);
        const int edge = 1024;
        var scale = Math.Min((float)edge / image.Width, (float)edge / image.Height);
        var width = Math.Max(1, (int)(image.Width * scale));
        var height = Math.Max(1, (int)(image.Height * scale));
        using var bitmap = new SKBitmap(edge, edge);
        using (var canvas = new SKCanvas(bitmap))
        {
            canvas.Clear(new SKColor(247, 249, 249));
            var x = (edge - width) / 2f;
            var y = (edge - height) / 2f;
            canvas.DrawImage(image, new SKRect(x, y, x + width, y + height), new SKSamplingOptions(SKFilterMode.Linear));
        }
        using var normalized = SKImage.FromBitmap(bitmap);
        using var output = normalized.Encode(SKEncodedImageFormat.Jpeg, 88);
        if (output is null || output.Size > Limit) throw new TryOnException(Invalid);
        return output.ToArray();
    }
}
