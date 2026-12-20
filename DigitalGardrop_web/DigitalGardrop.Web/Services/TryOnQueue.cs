using System.Collections.Concurrent;
using System.Threading.Channels;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Services;

public sealed record TryOnJob(Guid Id, int Owner, List<byte[]> Images, string? Measurements = null, int ProfileViewCount = 0, TryOnFaceArea? FaceArea = null);

// Tek web sunucusu. Fotoğraf diskteki iş kuyruğuna yazılmaz.
public sealed class TryOnQueue : BackgroundService
{
    private readonly ConcurrentDictionary<int, Guid> active = new();
    private readonly SemaphoreSlim slots = new(5);
    private readonly Channel<TryOnJob> queue = Channel.CreateBounded<TryOnJob>(5);
    private readonly IServiceScopeFactory scopes;
    private readonly ILogger<TryOnQueue> log;
    private readonly DateTime startedAt = DateTime.UtcNow;

    public TryOnQueue(IServiceScopeFactory scopes, ILogger<TryOnQueue> log)
    {
        this.scopes = scopes;
        this.log = log;
    }

    // Dosyaları çözmeden önce bellek ve kişi başı iş sınırını uygula.
    public bool Reserve(int owner, Guid id)
    {
        if (!slots.Wait(0)) return false;
        if (active.TryAdd(owner, id)) return true;
        slots.Release();
        return false;
    }

    public void Release(int owner)
    {
        if (active.TryRemove(owner, out _)) slots.Release();
    }
    public bool Enqueue(TryOnJob job) => queue.Writer.TryWrite(job);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            using var scope = scopes.CreateScope();
            var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
            await db.TryOnResults.Where(x => x.CreatedAt < startedAt &&
                    (x.Status == TryOnState.Pending || x.Status == TryOnState.Processing))
                .ExecuteUpdateAsync(s => s.SetProperty(x => x.Status, TryOnState.Failed)
                    .SetProperty(x => x.Error, "Sunucu yeniden başladı. Fotoğrafını seçip tekrar dene.")
                    .SetProperty(x => x.FinishedAt, DateTime.UtcNow), stoppingToken);
        }
        catch (Exception) when (!stoppingToken.IsCancellationRequested)
        {
            log.LogWarning("Bekleyen sanal denemeler güncellenemedi. Veritabanı şemasını kontrol edin.");
        }

        await foreach (var job in queue.Reader.ReadAllAsync(stoppingToken))
        {
            try { await ProcessAsync(job, stoppingToken); }
            catch (Exception) when (!stoppingToken.IsCancellationRequested)
            {
                log.LogWarning("Sanal deneme durumu kaydedilemedi. Deneme {Id}", job.Id);
            }
            finally
            {
                foreach (var image in job.Images) Array.Clear(image);
                job.Images.Clear();
                Release(job.Owner);
            }
        }
    }

    private async Task ProcessAsync(TryOnJob job, CancellationToken stoppingToken)
    {
        using var scope = scopes.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<ApplicationDbContext>();
        var row = db.TryOnResults.Where(x => x.Id == job.Id && x.UserId == job.Owner);
        int count = await row.Where(x => x.Status == TryOnState.Pending)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.Status, TryOnState.Processing), stoppingToken);
        if (count == 0) return; // Beklerken silinmiş.
        string? error = null;
        byte[]? result = null;
        try
        {
            using var timeout = CancellationTokenSource.CreateLinkedTokenSource(stoppingToken);
            timeout.CancelAfter(TimeSpan.FromSeconds(240));
            var provider = scope.ServiceProvider.GetRequiredService<ITryOnProvider>();
            result = await provider.GenerateAsync(job.Images, job.Measurements, job.ProfileViewCount, timeout.Token, job.FaceArea);
        }
        catch (TryOnException ex) { error = ex.Message; }
        catch (OperationCanceledException) { error = "İşlem zamanında tamamlanamadı. Tekrar deneyebilirsin."; }
        catch (Exception) { error = "Görsel servisine ulaşılamadı. Daha sonra tekrar dene."; }

        // Silinen iş asla yeniden eklenmez. Durum, adres ve görsel atomik olarak güncellenir.
        string? url = result == null ? null : $"/api/tryon/{job.Id:D}/image";
        var state = result == null ? TryOnState.Failed : TryOnState.Succeeded;
        await row.Where(x => x.Status == TryOnState.Processing)
            .ExecuteUpdateAsync(s => s.SetProperty(x => x.Status, state)
                .SetProperty(x => x.FinishedAt, DateTime.UtcNow)
                .SetProperty(x => x.ResultImageUrl, url)
                .SetProperty(x => x.ResultImage, result)
                .SetProperty(x => x.Error, error), CancellationToken.None);
    }
}
