using Acadora.SharedKernel;

namespace Acadora.Modules.Academic.Domain;

public sealed record GeoCoordinate(double Latitude, double Longitude);

public sealed class PrivateSessionLocation : AggregateRoot<Guid>
{
    public Guid SessionId { get; private set; }
    public Guid StudentId { get; private set; }
    public double TargetLatitude { get; private set; }
    public double TargetLongitude { get; private set; }
    public double AllowedRadiusMeters { get; private set; } = 200.0;
    public string Address { get; private set; } = string.Empty;

    private PrivateSessionLocation() { }

    public static PrivateSessionLocation Create(
        Guid tenantId,
        Guid sessionId,
        Guid studentId,
        double targetLatitude,
        double targetLongitude,
        string address,
        double allowedRadiusMeters = 200.0)
    {
        return new PrivateSessionLocation
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            SessionId = sessionId,
            StudentId = studentId,
            TargetLatitude = targetLatitude,
            TargetLongitude = targetLongitude,
            Address = address.Trim(),
            AllowedRadiusMeters = allowedRadiusMeters,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed record GeofenceValidationResult(
    bool IsWithinRadius,
    double DistanceMeters,
    string Message);

public sealed class GeofenceValidationEngine
{
    private const double EarthRadiusMeters = 6371000.0;

    public double CalculateDistanceMeters(GeoCoordinate point1, GeoCoordinate point2)
    {
        var lat1Rad = DegreesToRadians(point1.Latitude);
        var lat2Rad = DegreesToRadians(point2.Latitude);
        var deltaLatRad = DegreesToRadians(point2.Latitude - point1.Latitude);
        var deltaLonRad = DegreesToRadians(point2.Longitude - point1.Longitude);

        var a = Math.Sin(deltaLatRad / 2.0) * Math.Sin(deltaLatRad / 2.0) +
                Math.Cos(lat1Rad) * Math.Cos(lat2Rad) *
                Math.Sin(deltaLonRad / 2.0) * Math.Sin(deltaLonRad / 2.0);

        var c = 2.0 * Math.Atan2(Math.Sqrt(a), Math.Sqrt(1.0 - a));

        return Math.Round(EarthRadiusMeters * c, 1);
    }

    public GeofenceValidationResult ValidateLocation(
        GeoCoordinate teacherLocation,
        GeoCoordinate targetLocation,
        double maxAllowedRadiusMeters = 200.0)
    {
        var distance = CalculateDistanceMeters(teacherLocation, targetLocation);
        var isWithin = distance <= maxAllowedRadiusMeters;

        var msg = isWithin
            ? $"حضور مدرس در محل تایید شد (فاصله از مقصد: {distance} متر)"
            : $"عدم تطابق موقعیت مکانی: فاصله مدرس از مقصد ({distance} متر) بیشتر از شعاع مجاز ({maxAllowedRadiusMeters} متر) است";

        return new GeofenceValidationResult(isWithin, distance, msg);
    }

    private static double DegreesToRadians(double degrees) => degrees * (Math.PI / 180.0);
}
