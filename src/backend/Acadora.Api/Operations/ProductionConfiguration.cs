using Acadora.Api.Security;

namespace Acadora.Api.Operations;

/// <summary>
/// Phase 7 (§15): outside Development/Testing the API refuses to boot when a required production setting is missing or
/// unsafe, instead of silently substituting a development value, a fake provider or a fallback secret. Secrets themselves
/// (Jwt:Key, Storage:SigningSecret, Security:QrSecret, PaymentGateway:EncryptionKey, connection strings) are enforced by
/// <see cref="SecretsConfiguration"/> where they are read; this class covers the remaining operational settings.
/// Every message names the setting, never its value.
/// </summary>
public static class ProductionConfiguration
{
    public const string SmsProviderSetting = "Sms:Provider";
    public const string SmsProviderKavenegar = "Kavenegar";
    public const string SmsProviderMedianasms = "Medianasms";
    public const string SmsProviderMock = "Mock";

    public static IReadOnlyList<string> Validate(IConfiguration config, IHostEnvironment env)
    {
        var errors = new List<string>();
        if (SecretsConfiguration.IsLocalEnvironment(env)) return errors;

        // SMS: OTP login (the only owner bootstrap path) depends on it.
        var sms = config[SmsProviderSetting];
        if (string.IsNullOrWhiteSpace(sms))
            errors.Add($"'{SmsProviderSetting}' is not set (Kavenegar, Medianasms, or Mock outside Production).");
        else if (string.Equals(sms, SmsProviderMock, StringComparison.OrdinalIgnoreCase))
        {
            if (env.IsProduction()) errors.Add($"'{SmsProviderSetting}=Mock' is not allowed in Production (no SMS/OTP would ever be delivered).");
        }
        else if (string.Equals(sms, SmsProviderKavenegar, StringComparison.OrdinalIgnoreCase))
        {
            if (string.IsNullOrWhiteSpace(config["Sms:Kavenegar:ApiKey"])) errors.Add("'Sms:Kavenegar:ApiKey' is not configured.");
        }
        else if (string.Equals(sms, SmsProviderMedianasms, StringComparison.OrdinalIgnoreCase))
        {
            if (string.IsNullOrWhiteSpace(config["Sms:Medianasms:ApiKey"])) errors.Add("'Sms:Medianasms:ApiKey' is not configured.");
            if (string.IsNullOrWhiteSpace(config["Sms:Medianasms:Originator"])) errors.Add("'Sms:Medianasms:Originator' (sender line) is not configured.");
            var medianaBase = config["Sms:Medianasms:BaseUrl"];
            if (!string.IsNullOrWhiteSpace(medianaBase)
                && (!Uri.TryCreate(medianaBase, UriKind.Absolute, out var medianaUri) || medianaUri.Scheme != Uri.UriSchemeHttps))
                errors.Add("'Sms:Medianasms:BaseUrl' must be an absolute https URL (the access key is sent with every request).");
        }
        else errors.Add($"'{SmsProviderSetting}' has an unsupported value.");

        // File storage must be an explicit, persistent location (not the container's ephemeral app directory).
        var storageRoot = config["Storage:RootDirectory"];
        if (string.IsNullOrWhiteSpace(storageRoot))
            errors.Add("'Storage:RootDirectory' is not set (mount a persistent volume and point it there).");
        else if (!Path.IsPathRooted(storageRoot))
            errors.Add("'Storage:RootDirectory' must be an absolute path.");

        // Payment return URL is never taken from the request; production must use HTTPS.
        var publicBase = config["PaymentGateway:PublicBaseUrl"];
        if (string.IsNullOrWhiteSpace(publicBase) || !Uri.TryCreate(publicBase, UriKind.Absolute, out var baseUri))
            errors.Add("'PaymentGateway:PublicBaseUrl' must be an absolute URL.");
        else if (env.IsProduction() && baseUri.Scheme != Uri.UriSchemeHttps)
            errors.Add("'PaymentGateway:PublicBaseUrl' must use https in Production.");

        // Firebase is optional (push disabled when unset), but a configured path that does not exist is a broken deployment.
        var firebase = config["Firebase:CredentialsPath"];
        if (!string.IsNullOrWhiteSpace(firebase) && !File.Exists(firebase))
            errors.Add("'Firebase:CredentialsPath' is set but the file does not exist.");

        if (env.IsProduction() && !config.GetValue<bool>("Database:RequireRlsEnforcedRole"))
            errors.Add("'Database:RequireRlsEnforcedRole' must be true in Production.");

        if (env.IsProduction() && config.GetValue<bool>("Swagger:Enabled"))
            errors.Add("'Swagger:Enabled' must not be true in Production.");

        return errors;
    }

    public static void EnsureValid(IConfiguration config, IHostEnvironment env)
    {
        var errors = Validate(config, env);
        if (errors.Count > 0)
            throw new InvalidOperationException(
                $"Refusing to start in environment '{env.EnvironmentName}': " + string.Join(" ", errors) +
                " See docs/deployment-environments.md.");
    }
}
