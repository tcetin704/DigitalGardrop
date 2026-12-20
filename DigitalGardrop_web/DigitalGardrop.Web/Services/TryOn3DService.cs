using System.Buffers.Binary;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;

namespace DigitalGardrop.Web.Services;

public sealed record TryOn3DStatus(string Status, int Progress, bool Configured, string? Message = null);
public sealed record TryOn3DTask(string? TaskId, string Status, int Progress, DateTime UpdatedAt, string? Message = null);

/// <summary>Real textured GLB generation through Meshy v2; models remain outside wwwroot.</summary>
public sealed class TryOn3DService(IHttpClientFactory clients, IConfiguration config, IWebHostEnvironment env)
{
    private const string Api = "https://api.meshy.ai/openapi/v2/";
    private const long MaxGlbBytes = 80L * 1024 * 1024;
    private readonly SemaphoreSlim gate = new(1, 1);
    private string? Key => config["TryOn3D:ApiKey"] ?? config["MESHY_API_KEY"];
    public bool Configured => !string.IsNullOrWhiteSpace(Key);
    private string Folder(int owner, Guid id) => Path.Combine(env.ContentRootPath, "App_Data", "TryOnModels", owner.ToString(), id.ToString("N"));
    public string ModelPath(int owner, Guid id) => Path.Combine(Folder(owner, id), "model.glb");
    private string StatePath(int owner, Guid id) => Path.Combine(Folder(owner, id), "task.json");

    private async Task<TryOn3DTask?> Read(int owner, Guid id, CancellationToken ct) =>
        File.Exists(StatePath(owner, id))
            ? JsonSerializer.Deserialize<TryOn3DTask>(await File.ReadAllTextAsync(StatePath(owner, id), ct))
            : null;

    private async Task Save(int owner, Guid id, TryOn3DTask state)
    {
        Directory.CreateDirectory(Folder(owner, id));
        var temp = StatePath(owner, id) + ".tmp";
        try
        {
            await File.WriteAllTextAsync(temp, JsonSerializer.Serialize(state), CancellationToken.None);
            File.Move(temp, StatePath(owner, id), true);
        }
        finally { if (File.Exists(temp)) File.Delete(temp); }
    }

    private TryOn3DStatus View(TryOn3DTask? task) => new(task?.Status ?? "None", task?.Progress ?? 0, Configured, task?.Message);
    private HttpRequestMessage Request(HttpMethod method, string path)
    {
        if (!Configured) throw new TryOnException("3D servisi için Meshy API anahtarı henüz tanımlanmamış.");
        var request = new HttpRequestMessage(method, Api + path);
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", Key!.Trim());
        return request;
    }

    private static TryOnException ServiceError(int code) => new(code switch
    {
        401 or 403 => "Meshy API anahtarı veya model izni kabul edilmedi.",
        402 => "Meshy API kredisi yetersiz.",
        429 => "Meshy istek sınırına ulaştı. Daha sonra tekrar dene.",
        _ => "3D servisi isteği tamamlayamadı."
    });

    public async Task<TryOn3DStatus> Start(int owner, Guid id, byte[] image, CancellationToken ct)
    {
        await gate.WaitAsync(ct);
        try
        {
            if (File.Exists(ModelPath(owner, id))) return new("Succeeded", 100, Configured);
            var current = await Read(owner, id, ct);
            if (current is { Status: "Pending" or "Processing" or "Unknown" }) return View(current);
            if (!Configured) throw new TryOnException("Meshy API anahtarını sunucuda tanımla.");
            // Record uncertain requests too, so a connection failure cannot silently create repeated paid jobs.
            var initial = new TryOn3DTask(null, "Unknown", 0, DateTime.UtcNow,
                "İstek gönderildi; sonuç doğrulanamadı. Yeniden ücretli istek oluşturmadan önce Meshy hesabını kontrol et.");
            await Save(owner, id, initial);
            using var request = Request(HttpMethod.Post, "image-to-3d");
            request.Content = JsonContent.Create(new
            {
                image_url = "data:image/jpeg;base64," + Convert.ToBase64String(image),
                ai_model = "meshy-t2.5",
                target_polycount = 30000,
                should_texture = true,
                texture_model = "meshy-7",
                enable_pbr = true,
                target_formats = new[] { "glb" }
            });
            // Preserve task ID even if the browser closes during the provider call.
            using var response = await clients.CreateClient("TryOn3D").SendAsync(request, CancellationToken.None);
            if (!response.IsSuccessStatusCode)
            {
                var code = (int)response.StatusCode;
                if (code < 500)
                {
                    current = new(null, "Failed", 0, DateTime.UtcNow, ServiceError(code).Message);
                    await Save(owner, id, current);
                    return View(current);
                }
                return View(initial);
            }
            using var json = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(), cancellationToken: CancellationToken.None);
            var taskId = json.RootElement.GetProperty("id").GetString();
            if (!Guid.TryParse(taskId, out _)) return View(initial);
            current = new(taskId, "Pending", 0, DateTime.UtcNow);
            await Save(owner, id, current);
            return View(current);
        }
        catch (Exception ex) when (ex is HttpRequestException or JsonException or KeyNotFoundException or InvalidOperationException or OperationCanceledException)
        {
            return new("Unknown", 0, Configured, "3D isteği doğrulanamadı. Yeni ücretli istekten önce Meshy hesabını kontrol et.");
        }
        finally { gate.Release(); }
    }

    public async Task<TryOn3DStatus> Status(int owner, Guid id, CancellationToken ct)
    {
        await gate.WaitAsync(ct);
        try
        {
            if (File.Exists(ModelPath(owner, id))) return new("Succeeded", 100, Configured);
            var state = await Read(owner, id, ct);
            if (state?.TaskId is null || state.Status == "Failed" || !Configured) return View(state);
            if (DateTime.UtcNow - state.UpdatedAt < TimeSpan.FromSeconds(5)) return View(state);
            try
            {
                using var request = Request(HttpMethod.Get, "tasks/" + Uri.EscapeDataString(state.TaskId));
                using var response = await clients.CreateClient("TryOn3D").SendAsync(request, ct);
                if (!response.IsSuccessStatusCode)
                    return new(state.Status, state.Progress, Configured, ServiceError((int)response.StatusCode).Message);
                using var json = await JsonDocument.ParseAsync(await response.Content.ReadAsStreamAsync(ct), cancellationToken: ct);
                var root = json.RootElement;
                string? status = root.GetProperty("status").GetString();
                int progress = root.TryGetProperty("progress", out var p) && p.TryGetInt32(out int n) ? Math.Clamp(n, 0, 100) : 0;
                if (status == "SUCCEEDED")
                {
                    string? url = root.GetProperty("output").GetProperty("model_urls").GetProperty("glb").GetString();
                    await Download(owner, id, url, ct);
                    state = state with { Status = "Succeeded", Progress = 100, UpdatedAt = DateTime.UtcNow, Message = null };
                }
                else if (status is "FAILED" or "CANCELED")
                    state = state with { Status = "Failed", Progress = progress, UpdatedAt = DateTime.UtcNow, Message = "3D üretimi tamamlanamadı. İstersen yeniden başlat." };
                else
                    state = state with { Status = "Processing", Progress = progress, UpdatedAt = DateTime.UtcNow, Message = null };
                await Save(owner, id, state);
                return View(state);
            }
            catch (Exception ex) when (ex is HttpRequestException or JsonException or KeyNotFoundException or InvalidOperationException or IOException or TryOnException)
            { return new(state.Status, state.Progress, Configured, "3D sonucu henüz indirilemedi. Yenilemeyi tekrar dene."); }
        }
        finally { gate.Release(); }
    }

    private async Task Download(int owner, Guid id, string? rawUrl, CancellationToken ct)
    {
        if (!Uri.TryCreate(rawUrl, UriKind.Absolute, out var uri) || uri.Scheme != "https" ||
            !string.Equals(uri.Host, "assets.meshy.ai", StringComparison.OrdinalIgnoreCase) ||
            !uri.IsDefaultPort || !string.IsNullOrEmpty(uri.UserInfo))
            throw new TryOnException("Geçersiz 3D dosya adresi.");
        using var response = await clients.CreateClient("TryOn3DAssets").GetAsync(uri, HttpCompletionOption.ResponseHeadersRead, ct);
        response.EnsureSuccessStatusCode();
        if (response.Content.Headers.ContentLength > MaxGlbBytes) throw new TryOnException("3D dosyası çok büyük.");
        var temp = ModelPath(owner, id) + ".tmp";
        try
        {
            using var deadline = CancellationTokenSource.CreateLinkedTokenSource(ct);
            deadline.CancelAfter(TimeSpan.FromMinutes(2));
            await using (var input = await response.Content.ReadAsStreamAsync(deadline.Token))
            await using (var output = File.Create(temp))
            {
                byte[] buffer = new byte[64 * 1024];
                long total = 0;
                int count;
                while ((count = await input.ReadAsync(buffer, deadline.Token)) > 0)
                {
                    total += count;
                    if (total > MaxGlbBytes) throw new TryOnException("3D dosyası çok büyük.");
                    await output.WriteAsync(buffer.AsMemory(0, count), deadline.Token);
                }
            }
            // Validate GLB v2 and require embedded buffers/images; no remote model resources.
            using (var stream = File.OpenRead(temp))
            {
                byte[] header = new byte[20];
                stream.ReadExactly(header);
                int length = BinaryPrimitives.ReadInt32LittleEndian(header.AsSpan(12, 4));
                if (!header.AsSpan(0, 4).SequenceEqual("glTF"u8) ||
                    BinaryPrimitives.ReadInt32LittleEndian(header.AsSpan(4, 4)) != 2 ||
                    BinaryPrimitives.ReadUInt32LittleEndian(header.AsSpan(8, 4)) != stream.Length ||
                    !header.AsSpan(16, 4).SequenceEqual("JSON"u8) || length < 2 ||
                    length > 8 * 1024 * 1024 || length > stream.Length - 20)
                    throw new TryOnException("Geçersiz GLB dosyası.");
                var bytes = new byte[length]; stream.ReadExactly(bytes);
                using var json = JsonDocument.Parse(bytes);
                foreach (string field in new[] { "buffers", "images" })
                    if (json.RootElement.TryGetProperty(field, out var elements))
                        foreach (var element in elements.EnumerateArray())
                            if (element.TryGetProperty("uri", out var resource) &&
                                !(resource.GetString()?.StartsWith("data:", StringComparison.Ordinal) ?? false))
                                throw new TryOnException("Model harici kaynak içeriyor.");
            }
            File.Move(temp, ModelPath(owner, id), true);
        }
        finally { if (File.Exists(temp)) File.Delete(temp); }
    }

    public async Task Delete(int owner, Guid id, CancellationToken ct)
    {
        await gate.WaitAsync(ct);
        try
        {
            var task = await Read(owner, id, ct);
            if (Configured && task?.TaskId is not null)
            {
                using var request = Request(HttpMethod.Delete, "tasks/" + Uri.EscapeDataString(task.TaskId));
                using var response = await clients.CreateClient("TryOn3D").SendAsync(request, ct);
                if (!response.IsSuccessStatusCode && (int)response.StatusCode != 404)
                    throw ServiceError((int)response.StatusCode);
            }
            else if (task?.TaskId is not null)
                throw new TryOnException("Meshy kaydını silmek için API anahtarını yeniden tanımla.");
            // An unconfirmed request has no provider ID. The user must inspect their Meshy
            // dashboard separately; local removal is always possible for that state.
            if (Directory.Exists(Folder(owner, id))) Directory.Delete(Folder(owner, id), true);
        }
        finally { gate.Release(); }
    }
}
