# Multi-stage Dockerfile for Acadora (Academy OS) Backend
# Phase 7: builds from Acadora.slnx (the old Acadora.sln reference no longer existed), stamps release traceability
# (version / commit / build number / build time — reported by /healthz/live), runs as the non-root `app` user and
# ships curl for the container healthcheck. Secrets are never baked in (.dockerignore); they are injected at runtime.
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

ARG ACADORA_VERSION=0.0.0-local

# Copy solution and project definitions for fast layer caching
COPY Acadora.slnx ./
COPY Acadora.SharedKernel/Acadora.SharedKernel.csproj ./Acadora.SharedKernel/
COPY Acadora.Modules.Core/Acadora.Modules.Core.csproj ./Acadora.Modules.Core/
COPY Acadora.Modules.Academic/Acadora.Modules.Academic.csproj ./Acadora.Modules.Academic/
COPY Acadora.Modules.Finance/Acadora.Modules.Finance.csproj ./Acadora.Modules.Finance/
COPY Acadora.Infrastructure/Acadora.Infrastructure.csproj ./Acadora.Infrastructure/
COPY Acadora.Api/Acadora.Api.csproj ./Acadora.Api/

RUN dotnet restore Acadora.Api/Acadora.Api.csproj

# Copy entire source and build release binary
COPY . .
WORKDIR /src/Acadora.Api
RUN dotnet publish -c Release -o /app/publish /p:UseAppHost=false /p:Version=${ACADORA_VERSION} --no-restore

# Runtime production stage
FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
ARG ACADORA_VERSION=0.0.0-local
ARG ACADORA_GIT_COMMIT=unknown
ARG ACADORA_BUILD_NUMBER=unknown
ARG ACADORA_BUILD_TIME_UTC=unknown

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/lib/acadora/storage \
    && chown -R $APP_UID /var/lib/acadora

WORKDIR /app
EXPOSE 8080
ENV ASPNETCORE_URLS=http://+:8080 \
    DOTNET_RUNNING_IN_CONTAINER=true \
    Storage__RootDirectory=/var/lib/acadora/storage \
    ACADORA_VERSION=${ACADORA_VERSION} \
    ACADORA_GIT_COMMIT=${ACADORA_GIT_COMMIT} \
    ACADORA_BUILD_NUMBER=${ACADORA_BUILD_NUMBER} \
    ACADORA_BUILD_TIME_UTC=${ACADORA_BUILD_TIME_UTC}

LABEL org.opencontainers.image.title="acadora-api" \
      org.opencontainers.image.version="${ACADORA_VERSION}" \
      org.opencontainers.image.revision="${ACADORA_GIT_COMMIT}"

COPY --from=build /app/publish .
USER $APP_UID
ENTRYPOINT ["dotnet", "Acadora.Api.dll"]
