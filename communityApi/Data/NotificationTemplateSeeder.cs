using Community.Api.Models.Notifications;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Data;

public static class NotificationTemplateSeeder
{
    public static async Task SeedAsync(ApplicationDbContext db, ILogger logger)
    {
        NotificationTemplate[] defaults =
        [
            T("water_supply_alert", "Water Supply Alert", "Utilities",
                "Water supply update", "Water supply schedule update for your sector.",
                "Check the Water Supply calendar for open days.", "View schedule", "water_supply"),
            T("community_announcement", "Community Announcement", "Community",
                "Community announcement", "Important update for NeighborHub residents.",
                null, "Open", "official_updates"),
            T("sales_and_offers", "Sales and Offers", "Sales",
                "Special offer", "A new offer is available in the community.",
                null, "View offer", "official_updates"),
            T("new_product", "New Product", "Products",
                "New product available", "A new product has been added for residents.",
                null, "View product", "official_updates"),
            T("sales_point_update", "Sales Point Update", "Sales",
                "Sales point update", "A sales point schedule or location has changed.",
                null, "Details", "official_updates"),
            T("fruit_veg_availability", "Fruit and Vegetable Availability", "Market",
                "Fresh produce available", "Fruit and vegetable availability has been updated.",
                null, "View", "official_updates"),
            T("service_update", "Service Update", "Services",
                "Service update", "A community service schedule has changed.",
                null, "Open", "home"),
            T("maintenance_alert", "Maintenance Alert", "Maintenance",
                "Maintenance notice", "Scheduled maintenance may affect community services.",
                null, "Details", "official_updates"),
            T("general_announcement", "General Announcement", "General",
                "Announcement", "NeighborHub has a new announcement for residents.",
                null, "Read more", "official_updates"),
            T("custom_notification", "Custom Notification", "Custom",
                "Custom notification", "Write your message for residents.",
                null, null, "official_updates"),
        ];

        try
        {
            if (!await db.Database.CanConnectAsync())
                return;

            var existing = await db.NotificationTemplates
                .Select(t => t.TemplateKey)
                .ToListAsync();

            var missing = defaults
                .Where(t => !existing.Contains(t.TemplateKey))
                .ToList();

            if (missing.Count == 0)
                return;

            db.NotificationTemplates.AddRange(missing);
            await db.SaveChangesAsync();
            logger.LogInformation("Seeded {Count} notification templates.", missing.Count);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Notification template seeding failed.");
            throw;
        }
    }

    static NotificationTemplate T(
        string key,
        string name,
        string category,
        string title,
        string message,
        string? description,
        string? action,
        string? deepLink) =>
        new()
        {
            TemplateKey = key,
            TemplateName = name,
            Category = category,
            DefaultTitle = title,
            DefaultMessage = message,
            DefaultFullDescription = description,
            DefaultActionLabel = action,
            DefaultDeepLink = deepLink,
            IsActive = true,
            SortOrder = 0,
        };
}
