using Microsoft.Extensions.Configuration;
using StudioPass.Web;

namespace StudioPass.Web.Tests;

public class StatusReportTests
{
    private static IConfiguration Config(Dictionary<string, string?> values) =>
        new ConfigurationBuilder().AddInMemoryCollection(values).Build();

    [Fact]
    public void Resolved_references_are_reported_without_their_values()
    {
        var report = StatusReport.From(Config(new()
        {
            ["Web:Greeting"] = "hello",
            ["Web:DemoSecret"] = "secret-from-app-configuration",
            ["Web:AppSettingSecret"] = "secret-from-app-service",
        }));

        Assert.Equal(new StatusReport("hello", true, true), report);
    }

    [Fact]
    public void Unresolved_app_service_reference_counts_as_not_resolved()
    {
        var report = StatusReport.From(Config(new()
        {
            ["Web:AppSettingSecret"] = "@Microsoft.KeyVault(VaultName=kv;SecretName=demo-secret)",
        }));

        Assert.False(report.AppSettingSecretResolved);
    }

    [Fact]
    public void Missing_settings_are_reported_as_missing()
    {
        var report = StatusReport.From(Config([]));

        Assert.Equal(new StatusReport(null, false, false), report);
    }
}
