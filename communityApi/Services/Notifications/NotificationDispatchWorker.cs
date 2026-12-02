namespace Community.Api.Services.Notifications;

public sealed class NotificationDispatchWorker(
    IServiceScopeFactory scopeFactory,
    ILogger<NotificationDispatchWorker> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        // Delay startup so the web host can finish bootstrapping.
        try
        {
            await Task.Delay(TimeSpan.FromSeconds(8), stoppingToken);
        }
        catch (OperationCanceledException)
        {
            return;
        }

        while (!stoppingToken.IsCancellationRequested)
        {
            try
            {
                using var scope = scopeFactory.CreateScope();
                var dispatch = scope.ServiceProvider
                    .GetRequiredService<NotificationDispatchService>();

                await dispatch.PlanUpcomingExecutionsAsync(stoppingToken);
                await dispatch.ProcessDueExecutionsAsync(stoppingToken);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Notification dispatch worker iteration failed.");
            }

            try
            {
                await Task.Delay(TimeSpan.FromSeconds(45), stoppingToken);
            }
            catch (OperationCanceledException)
            {
                break;
            }
        }
    }
}
