# Multi-stage Dockerfile for Acadora (Academy OS) Backend
FROM mcr.microsoft.com/dotnet/sdk:10.0-preview AS build
WORKDIR /src

# Copy solution and project definitions for fast layer caching
COPY Acadora.sln ./
COPY Acadora.SharedKernel/Acadora.SharedKernel.csproj ./Acadora.SharedKernel/
COPY Acadora.Modules.Core/Acadora.Modules.Core.csproj ./Acadora.Modules.Core/
COPY Acadora.Modules.Academic/Acadora.Modules.Academic.csproj ./Acadora.Modules.Academic/
COPY Acadora.Modules.Finance/Acadora.Modules.Finance.csproj ./Acadora.Modules.Finance/
COPY Acadora.Infrastructure/Acadora.Infrastructure.csproj ./Acadora.Infrastructure/
COPY Acadora.Api/Acadora.Api.csproj ./Acadora.Api/

RUN dotnet restore

# Copy entire source and build release binary
COPY . .
WORKDIR /src/Acadora.Api
RUN dotnet publish -c Release -o /app/publish /p:UseAppHost=false

# Runtime production stage
FROM mcr.microsoft.com/dotnet/aspnet:10.0-preview AS runtime
WORKDIR /app
EXPOSE 8080
ENV ASPNETCORE_URLS=http://+:8080
ENV DOTNET_RUNNING_IN_CONTAINER=true

COPY --from=build /app/publish .
ENTRYPOINT ["dotnet", "Acadora.Api.dll"]
