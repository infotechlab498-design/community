using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Options;

namespace Community.Api.Services.Notifications;

public sealed class FirebaseOptions
{
    public const string SectionName = "Firebase";

    public string? ProjectId { get; set; }

    /// <summary>Raw service-account JSON, or a filesystem path to the JSON file.</summary>
    public string? ServiceAccountJson { get; set; }
}

public sealed class FcmSendResult
{
    public bool ProviderConfigured { get; init; }
    public bool Accepted { get; init; }
    public string? ProviderMessageId { get; init; }
    public string? Error { get; init; }
}

/// <summary>
/// FCM HTTP v1 sender. When credentials are missing, reports SkippedNoProvider honestly.
/// </summary>
public sealed class FcmPushService
{
    readonly FirebaseOptions _options;
    readonly IHttpClientFactory _httpClientFactory;
    readonly ILogger<FcmPushService> _logger;
    readonly object _gate = new();
    string? _accessToken;
    DateTime _accessTokenExpiresUtc = DateTime.MinValue;

    public FcmPushService(
        IOptions<FirebaseOptions> options,
        IHttpClientFactory httpClientFactory,
        ILogger<FcmPushService> logger)
    {
        _options = options.Value;
        _httpClientFactory = httpClientFactory;
        _logger = logger;
    }

    public bool IsConfigured
    {
        get
        {
            var json = ResolveServiceAccountJson();
            return !string.IsNullOrWhiteSpace(_options.ProjectId) &&
                   !string.IsNullOrWhiteSpace(json);
        }
    }

    public async Task<FcmSendResult> SendAsync(
        string? fcmToken,
        string title,
        string body,
        IDictionary<string, string>? data,
        CancellationToken ct)
    {
        if (!IsConfigured)
        {
            return new FcmSendResult
            {
                ProviderConfigured = false,
                Accepted = false,
                Error = "Firebase credentials are not configured.",
            };
        }

        if (string.IsNullOrWhiteSpace(fcmToken))
        {
            return new FcmSendResult
            {
                ProviderConfigured = true,
                Accepted = false,
                Error = "Device has no FCM token.",
            };
        }

        try
        {
            var accessToken = await GetAccessTokenAsync(ct);
            var client = _httpClientFactory.CreateClient("fcm");
            var url = $"https://fcm.googleapis.com/v1/projects/{_options.ProjectId}/messages:send";

            var payload = new
            {
                message = new
                {
                    token = fcmToken,
                    notification = new { title, body },
                    data = data ?? new Dictionary<string, string>(),
                    android = new { priority = "HIGH" },
                }
            };

            using var request = new HttpRequestMessage(HttpMethod.Post, url);
            request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", accessToken);
            request.Content = new StringContent(
                JsonSerializer.Serialize(payload),
                Encoding.UTF8,
                "application/json");

            using var response = await client.SendAsync(request, ct);
            var responseText = await response.Content.ReadAsStringAsync(ct);

            if (!response.IsSuccessStatusCode)
            {
                _logger.LogWarning("FCM send failed: {Status} {Body}", response.StatusCode, responseText);
                return new FcmSendResult
                {
                    ProviderConfigured = true,
                    Accepted = false,
                    Error = Truncate(responseText, 500),
                };
            }

            string? messageName = null;
            try
            {
                using var doc = JsonDocument.Parse(responseText);
                if (doc.RootElement.TryGetProperty("name", out var nameProp))
                    messageName = nameProp.GetString();
            }
            catch
            {
                // ignore parse issues
            }

            return new FcmSendResult
            {
                ProviderConfigured = true,
                Accepted = true,
                ProviderMessageId = messageName,
            };
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "FCM send threw.");
            return new FcmSendResult
            {
                ProviderConfigured = true,
                Accepted = false,
                Error = Truncate(ex.Message, 500),
            };
        }
    }

    async Task<string> GetAccessTokenAsync(CancellationToken ct)
    {
        lock (_gate)
        {
            if (_accessToken is not null && DateTime.UtcNow < _accessTokenExpiresUtc.AddMinutes(-2))
                return _accessToken;
        }

        // Lightweight JWT assertion without Google.Apis dependency:
        // Prefer Google credential JSON via OAuth token endpoint.
        var saJson = ResolveServiceAccountJson()
                     ?? throw new InvalidOperationException("Missing Firebase service account.");

        using var saDoc = JsonDocument.Parse(saJson);
        var root = saDoc.RootElement;
        var clientEmail = root.GetProperty("client_email").GetString()
                          ?? throw new InvalidOperationException("service account missing client_email");
        var privateKey = root.GetProperty("private_key").GetString()
                         ?? throw new InvalidOperationException("service account missing private_key");
        var tokenUri = root.TryGetProperty("token_uri", out var tu)
            ? tu.GetString() ?? "https://oauth2.googleapis.com/token"
            : "https://oauth2.googleapis.com/token";

        var now = DateTimeOffset.UtcNow;
        var header = Base64Url(Encoding.UTF8.GetBytes("""{"alg":"RS256","typ":"JWT"}"""));
        var claimObj = $"{{\"iss\":\"{clientEmail}\",\"scope\":\"https://www.googleapis.com/auth/firebase.messaging\",\"aud\":\"{tokenUri}\",\"iat\":{now.ToUnixTimeSeconds()},\"exp\":{now.AddMinutes(55).ToUnixTimeSeconds()}}}";
        var claims = Base64Url(Encoding.UTF8.GetBytes(claimObj));
        var unsigned = $"{header}.{claims}";

        using var rsa = System.Security.Cryptography.RSA.Create();
        rsa.ImportFromPem(privateKey);
        var signature = rsa.SignData(
            Encoding.ASCII.GetBytes(unsigned),
            System.Security.Cryptography.HashAlgorithmName.SHA256,
            System.Security.Cryptography.RSASignaturePadding.Pkcs1);
        var jwt = $"{unsigned}.{Base64Url(signature)}";

        var client = _httpClientFactory.CreateClient("fcm");
        using var form = new FormUrlEncodedContent(new Dictionary<string, string>
        {
            ["grant_type"] = "urn:ietf:params:oauth:grant-type:jwt-bearer",
            ["assertion"] = jwt,
        });
        using var tokenResponse = await client.PostAsync(tokenUri, form, ct);
        var tokenBody = await tokenResponse.Content.ReadAsStringAsync(ct);
        if (!tokenResponse.IsSuccessStatusCode)
            throw new InvalidOperationException($"FCM OAuth failed: {Truncate(tokenBody, 300)}");

        using var tokenDoc = JsonDocument.Parse(tokenBody);
        var accessToken = tokenDoc.RootElement.GetProperty("access_token").GetString()
                          ?? throw new InvalidOperationException("OAuth response missing access_token");
        var expiresIn = tokenDoc.RootElement.TryGetProperty("expires_in", out var exp)
            ? exp.GetInt32()
            : 3500;

        lock (_gate)
        {
            _accessToken = accessToken;
            _accessTokenExpiresUtc = DateTime.UtcNow.AddSeconds(expiresIn);
            return _accessToken;
        }
    }

    string? ResolveServiceAccountJson()
    {
        var value = _options.ServiceAccountJson;
        if (string.IsNullOrWhiteSpace(value))
            return null;

        var trimmed = value.Trim();
        if (trimmed.StartsWith('{'))
            return trimmed;

        if (File.Exists(trimmed))
            return File.ReadAllText(trimmed);

        return null;
    }

    static string Base64Url(byte[] data) =>
        Convert.ToBase64String(data).TrimEnd('=').Replace('+', '-').Replace('/', '_');

    static string Truncate(string value, int max) =>
        value.Length <= max ? value : value[..max];
}
