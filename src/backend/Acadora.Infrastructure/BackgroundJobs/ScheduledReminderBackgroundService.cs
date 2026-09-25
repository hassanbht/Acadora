using Acadora.SharedKernel;
using Acadora.Infrastructure.Persistence;
using Acadora.Infrastructure.Services;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;

namespace Acadora.Infrastructure.BackgroundJobs;

/// <summary>
/// P1-057: هر ۵ دقیقه <see cref="ScheduledReminderEngine"/> را برای همه tenant ها (بدون فیلتر —
/// همان الگوی <see cref="OutboxProcessorBackgroundService"/>) اجرا می‌کند تا یادآوری کلاس/سررسید
/// قسط/اتمام بسته واقعاً و بدون دخالت دستی ارسال شوند.
/// </summary>
public sealed class ScheduledReminderBackgroundService : BackgroundService
{
    private readonly IServiceProvider _serviceProvider;
    private readonly ILogger<ScheduledReminderBackgroundService> _logger;
    private readonly TimeSpan _pollingInterval;

    public ScheduledReminderBackgroundService(
        IServiceProvider serviceProvider,
        ILogger<ScheduledReminderBackgroundService> logger,
        TimeSpan? pollingInterval = null)
    {
        _serviceProvider = serviceProvider;
        _logger = logger;
        _pollingInterval = pollingInterval ?? TimeSpan.FromMinutes(5);
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        _logger.LogInformation("Scheduled Reminder Service started.");

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = _serviceProvider.CreateScope();
                // Phase 1 (tenant fail-closed): این سرویس عمداً روی همه tenantها کار می‌کند؛ bypass صریح.
                scope.ServiceProvider.GetRequiredService<TenantContext>().IsSystemContext = true;
                var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                var engine = scope.ServiceProvider.GetRequiredService<ScheduledReminderEngine>();

                var result = await engine.RunOnceAsync(db, DateTime.UtcNow, stoppingToken);
                if (result.ClassReminders + result.InstallmentDueReminders + result.PackageExhaustedReminders > 0)
                {
                    _logger.LogInformation(
                        "Scheduled reminders sent: {ClassReminders} class, {InstallmentReminders} installment-due, {PackageReminders} package-exhausted",
                        result.ClassReminders, result.InstallmentDueReminders, result.PackageExhaustedReminders);
                }
            }
            catch (Exception ex) when (!stoppingToken.IsCancellationRequested)
            {
                _logger.LogError(ex, "Error occurred during scheduled reminder cycle.");
            }

            await Task.Delay(_pollingInterval, stoppingToken);
        }

        _logger.LogInformation("Scheduled Reminder Service stopped.");
    }
}
