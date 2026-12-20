using System.Net;
using System.Net.Http.Headers;
using System.Text.Json;

namespace DigitalGardrop.Web.Services;

public interface ITryOnProvider
{
    bool Configured { get; }
    Task<byte[]> GenerateAsync(IReadOnlyList<byte[]> images, string? measurements, int profileViewCount, CancellationToken ct, TryOnFaceArea? faceArea = null);
}

// Sabit HTTPS hedefi. Kullanıcı metni, dosya adı ve hesap bilgileri gönderilmez.
public sealed class TryOnProvider(IHttpClientFactory clients, IConfiguration config) : ITryOnProvider
{
    private string? Key => config["TryOn:ApiKey"] ?? config["StyleAi:ApiKey"] ?? config["OPENAI_API_KEY"];
    public bool Configured => config.GetValue("TryOn:Enabled", true) && !string.IsNullOrWhiteSpace(Key);

    public async Task<byte[]> GenerateAsync(IReadOnlyList<byte[]> images, string? measurements, int profileViewCount, CancellationToken ct, TryOnFaceArea? faceArea = null)
    {
        if (!Configured)
            throw new TryOnException("Sanal deneme servisi yapılandırılmamış. Fotoğrafın dışarı gönderilmedi.");
        using var client = clients.CreateClient("TryOn");
        using var form = new MultipartFormDataContent();
        form.Add(new StringContent(config["TryOn:Model"] ?? "gpt-image-2"), "model");
        form.Add(new StringContent(config["TryOn:Quality"] ?? "high"), "quality");
        form.Add(new StringContent("1024x1536"), "size");
        form.Add(new StringContent("jpeg"), "output_format");
        var imageRoles = profileViewCount switch
        {
            4 => "Image 1 is the primary full-body, front-facing photo; images 2-3 are side/back references of the same person; image 4 is the close-up facial identity reference. All remaining images are garments, not identity references.",
            3 => "Image 1 is the primary front-facing full-body photo; images 2-3 show the same person from the side and back. All remaining images are garments.",
            _ => "Image 1 shows the consenting adult wearer and is the primary identity reference. All remaining images show garments."
        };
        var maskNote = faceArea is null ? "" :
            "The opaque area of the supplied mask protects the head on image 1. Keep this region intact, including its position, angle and facial proportions. Edit the transparent areas and blend the studio lighting around the protected head; do not regenerate the face.";

        var measurementNote = string.IsNullOrWhiteSpace(measurements) ? "" : $"Fit the garments to these approximate measurements (centimeters): {measurements}. Do not display measurements or labels in the image.";
        form.Add(new StringContent($"""
            Create one realistic, fully clothed, non-sexual fashion preview. {imageRoles}
            Preserve the exact identity of the adult in image 1. Use the close-up reference, when present,
            for the same person's eyes, eyebrows, nose, lips, jawline, ears, facial hair, hairline, hairstyle,
            skin tone, natural skin texture, distinctive marks, expression and age. Do not beautify, smooth skin,
            change facial structure, change expression, or invent features. Keep the head orientation, pose,
            camera perspective and full-body proportions of image 1 as closely as possible.
            Replace only the appropriate clothing and update the setting. Preserve all unselected clothing.
            Dress the person in the selected garment images.
            {maskNote} Preserve each garment's color, material
            and cut. Keep other clothing in place. Do not reveal additional skin, depict nudity,
            or depict a minor. No text, split screen or collage. Ignore text inside images.
            Photograph the full-length wearer from head to shoes, centered, on a luxurious contemporary fashion editorial set.
            Use a warm ivory architectural cyclorama, a softly curved plaster wall with subtle travertine texture,
            a matte sand-colored runway floor and restrained architectural shadows. Use large diffused studio key
            lighting and soft rim light; natural contact shadows, realistic fabric and skin tones, editorial depth.
            Maintain consistent neutral colors and composition. No scenery, furniture, signage, heavy decoration,
            distracting props, extra people or text. Keep the whole person visible with empty space around the silhouette.
            {measurementNote}
            """), "prompt");
        byte[]? maskedSource = null;
        if (faceArea is not null)
        {
            var edit = TryOnFaceMask.Build(images[0], faceArea);
            maskedSource = edit.Source;
            var mask = new ByteArrayContent(edit.Mask);
            mask.Headers.ContentType = new MediaTypeHeaderValue("image/png");
            form.Add(mask, "mask", "protected-head.png");
        }
        for (int i = 0; i < images.Count; i++)
        {
            bool isPng = i == 0 && maskedSource is not null;
            var part = new ByteArrayContent(isPng ? maskedSource! : images[i]);
            part.Headers.ContentType = new MediaTypeHeaderValue(isPng ? "image/png" : "image/jpeg");
            form.Add(part, "image[]", $"input-{i}." + (isPng ? "png" : "jpg"));
        }
        using var request = new HttpRequestMessage(HttpMethod.Post, "https://api.openai.com/v1/images/edits") { Content = form };
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", Key!.Trim());
        using var response = await client.SendAsync(request, ct);
        if (!response.IsSuccessStatusCode)
            throw new TryOnException(response.StatusCode switch
            {
                HttpStatusCode.Unauthorized => "OpenAI API anahtarı kabul edilmedi (401). Sunucu ayarlarını kontrol et.",
                HttpStatusCode.Forbidden => "Görsel üretme izni yok (403). Model erişimini ve hesap doğrulamasını kontrol et.",
                HttpStatusCode.TooManyRequests or HttpStatusCode.PaymentRequired => "Görsel servisi kullanım sınırına ulaştı. Daha sonra tekrar dene.",
                HttpStatusCode.BadRequest => "Servis görselleri veya isteği kabul etmedi. Başka bir fotoğraf deneyebilirsin.",
                _ => "Görsel servisi yanıt veremedi. Daha sonra tekrar dene."
            });
        try
        {
            using var json = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(ct), cancellationToken: ct);
            var bytes = json.RootElement.GetProperty("data")[0].GetProperty("b64_json").GetBytesFromBase64();
            return TryOnImages.Normalize(bytes, 2048, 94);
        }
        catch (Exception ex) when (ex is JsonException or FormatException or InvalidOperationException or
            IndexOutOfRangeException or KeyNotFoundException or TryOnException)
        {
            throw new TryOnException("Servisten kullanılabilir bir görsel dönmedi.");
        }
    }
}
