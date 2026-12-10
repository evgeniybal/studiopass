var builder = DistributedApplication.CreateBuilder(args);
builder.AddDotnetProject("web", "../StudioPass.Web/StudioPass.Web.csproj");

builder.Build().Run();
