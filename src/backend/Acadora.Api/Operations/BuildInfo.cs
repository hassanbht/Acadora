using System.Reflection;

namespace Acadora.Api.Operations;

/// <summary>
/// Phase 7 (§56): which build is running. Values are stamped at image build time (Dockerfile build args →
/// <c>ACADORA_GIT_COMMIT</c>, <c>ACADORA_BUILD_NUMBER</c>, <c>ACADORA_BUILD_TIME_UTC</c>; the assembly
/// InformationalVersion carries the release version). "unknown" means the binary was not built by the release pipeline.
/// </summary>
public sealed record BuildInfo(string Version, string Commit, string BuildNumber, string BuildTimeUtc, string? LatestMigration)
{
    public static BuildInfo FromEnvironment(string? latestMigration = null)
    {
        var informational = typeof(BuildInfo).Assembly.GetCustomAttribute<AssemblyInformationalVersionAttribute>()?.InformationalVersion ?? "0.0.0";
        // The SDK appends "+<sourcerevision>" — keep only the version part.
        var version = informational.Split('+')[0];
        return new BuildInfo(
            version,
            Env("ACADORA_GIT_COMMIT"),
            Env("ACADORA_BUILD_NUMBER"),
            Env("ACADORA_BUILD_TIME_UTC"),
            latestMigration);
    }

    private static string Env(string name)
    {
        var value = Environment.GetEnvironmentVariable(name);
        return string.IsNullOrWhiteSpace(value) ? "unknown" : value.Trim();
    }
}
