using Azure.Core;
using Azure.Identity;

namespace Microsoft.Extensions.Hosting;

/// <summary>
/// The one Azure credential of a StudioPass service, chosen explicitly instead of DefaultAzureCredential probing
/// a chain (which can stall at startup, e.g. on WSL, and makes "who am I in Azure" depend on the machine).
/// </summary>
public static class AzureCredentials
{
    /// <summary>
    /// In Azure (AZURE_CLIENT_ID set by Bicep): the app's user-assigned managed identity.
    /// Locally: the developer's <c>az login</c>, which has data roles on dev resources only (ADR-0001).
    /// </summary>
    public static TokenCredential Create(IHostApplicationBuilder builder)
    {
        ArgumentNullException.ThrowIfNull(builder);

        var managedIdentityClientId = builder.Configuration["AZURE_CLIENT_ID"];
        return string.IsNullOrEmpty(managedIdentityClientId)
            ? new AzureCliCredential()
            : new ManagedIdentityCredential(ManagedIdentityId.FromUserAssignedClientId(managedIdentityClientId));
    }
}
