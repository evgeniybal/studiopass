namespace StudioPass.Web;

/// <summary>
/// What the app could read from Azure: the greeting from App Configuration and whether each of the two
/// Key Vault references resolved. Secret values are never returned.
/// </summary>
public sealed record StatusReport(string? Greeting, bool AppConfigSecretResolved, bool AppSettingSecretResolved)
{
    // App Service leaves an unresolved app setting reference as the literal "@Microsoft.KeyVault(...)".
    private const string UnresolvedAppSettingReference = "@Microsoft.KeyVault";

    public static StatusReport From(IConfiguration config)
    {
        ArgumentNullException.ThrowIfNull(config);

        var appSettingSecret = config["Web:AppSettingSecret"];
        return new StatusReport(
            Greeting: config["Web:Greeting"],
            // Web:DemoSecret is a Key Vault reference in App Configuration, resolved by the app itself.
            AppConfigSecretResolved: !string.IsNullOrEmpty(config["Web:DemoSecret"]),
            // Web__AppSettingSecret is a Key Vault reference in App Service app settings, resolved by the platform.
            AppSettingSecretResolved: !string.IsNullOrEmpty(appSettingSecret)
                && !appSettingSecret.StartsWith(UnresolvedAppSettingReference, StringComparison.Ordinal));
    }
}
