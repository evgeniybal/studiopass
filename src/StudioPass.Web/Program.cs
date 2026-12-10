var builder = WebApplication.CreateBuilder(args);
builder.AddServiceDefaults();      // OpenTelemetry, health checks, service discovery, resilience

var app = builder.Build();
app.MapDefaultEndpoints();         // /health and /alive (Development only by default)

app.MapGet("/", () => "StudioPass скоро откроется");

app.Run();