using Acadora.Modules.Academic.Domain;
using Acadora.Modules.Core.Domain;
using Microsoft.EntityFrameworkCore;

namespace Acadora.Infrastructure.Persistence;

/// پیاده‌سازی واقعی ISyncStateProvider بر پایه همان جدول ClassSession که مسیر REST مستقیم حضور و غیاب می‌نویسد
/// (جایگزین DefaultSyncStateProvider که وضعیت را فقط در حافظه نگه می‌داشت و هیچ‌وقت با REST واقعی هماهنگ نبود).
public sealed class EfSyncStateProvider : ISyncStateProvider
{
    private readonly AppDbContext _db;

    public EfSyncStateProvider(AppDbContext db) => _db = db;

    public async Task<bool> IsSessionFinalizedAsync(Guid sessionId)
    {
        var session = await _db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
        return session?.Status == SessionStatus.Finalized;
    }

    public async Task<bool> IsSessionCancelledAsync(Guid sessionId)
    {
        var session = await _db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
        return session?.Status == SessionStatus.Cancelled;
    }

    public async Task<string> GetSessionServerStateJsonAsync(Guid sessionId)
    {
        var session = await _db.ClassSessions.FirstOrDefaultAsync(s => s.Id == sessionId);
        return session == null
            ? "{\"status\":\"NotFound\"}"
            : $"{{\"status\":\"{session.Status}\"}}";
    }
}
