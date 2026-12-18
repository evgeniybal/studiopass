var builder = DistributedApplication.CreateBuilder(args);

// Locally the app works against the REAL dev resources in Azure with your `az login` (ADR-0001).
// The endpoint is not a secret, but it is environment-specific: keep it in user secrets, not in git:
//   dotnet user-secrets --project src/StudioPass.AppHost set AppConfig:Endpoint "<appConfigEndpoint output>"
builder.AddDotnetProject("web", "../StudioPass.Web/StudioPass.Web.csproj")
    .WithEnvironment("AppConfig__Endpoint", builder.Configuration["AppConfig:Endpoint"]);

builder.Build().Run();
