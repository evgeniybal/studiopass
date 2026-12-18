using StudioPass.Web;

var builder = WebApplication.CreateBuilder(args);
builder.AddServiceDefaults(); // OpenTelemetry (+ Azure Monitor in Azure), health checks, resilience

// In Azure: the user-assigned managed identity (AZURE_CLIENT_ID app setting).
// Locally: your `az login`. Same code, no keys anywhere. See AzureCredentials in ServiceDefaults.
var credential = AzureCredentials.Create(builder);

var appConfigEndpoint = builder.Configuration["AppConfig:Endpoint"];
if (!string.IsNullOrEmpty(appConfigEndpoint))
{
    builder.Configuration.AddAzureAppConfiguration(options => options
        .Connect(new Uri(appConfigEndpoint), credential)
        .Select("Web:*")
        // Key Vault references in App Configuration are resolved by the app, with its own identity.
        .ConfigureKeyVault(keyVault => keyVault.SetCredential(credential)));
}

var app = builder.Build();
app.MapDefaultEndpoints(); // /health and /alive

app.MapGet("/", () => "StudioPass скоро откроется");

// Shows WHERE settings came from and whether secrets resolved, never the secret values.
app.MapGet("/api/status", (IConfiguration config) => StatusReport.From(config));

app.Run();
