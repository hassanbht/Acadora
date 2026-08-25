namespace Acadora.SharedKernel;

public readonly struct Money : IEquatable<Money>, IComparable<Money>
{
    public long Rials { get; }

    public Money(long rials)
    {
        if (rials < 0)
            throw new ArgumentOutOfRangeException(nameof(rials), "Money cannot be negative in this domain.");
        Rials = rials;
    }

    public static Money Zero => new(0);

    public static Money FromRials(long rials) => new(rials);
    public static Money FromTomans(long tomans) => new(tomans * 10);

    public long ToTomans() => Rials / 10;

    public static Money operator +(Money a, Money b) => new(a.Rials + b.Rials);
    
    public static Money operator -(Money a, Money b)
    {
        if (a.Rials < b.Rials)
            throw new InvalidOperationException("Resulting money would be negative.");
        return new(a.Rials - b.Rials);
    }

    public static Money operator *(Money a, decimal factor)
    {
        if (factor < 0)
            throw new ArgumentOutOfRangeException(nameof(factor), "Factor cannot be negative.");
        return new((long)Math.Round(a.Rials * factor, MidpointRounding.AwayFromZero));
    }

    public static bool operator >(Money a, Money b) => a.Rials > b.Rials;
    public static bool operator <(Money a, Money b) => a.Rials < b.Rials;
    public static bool operator >=(Money a, Money b) => a.Rials >= b.Rials;
    public static bool operator <=(Money a, Money b) => a.Rials <= b.Rials;
    public static bool operator ==(Money a, Money b) => a.Rials == b.Rials;
    public static bool operator !=(Money a, Money b) => a.Rials != b.Rials;

    public bool Equals(Money other) => Rials == other.Rials;
    public override bool Equals(object? obj) => obj is Money other && Equals(other);
    public override int GetHashCode() => Rials.GetHashCode();
    public int CompareTo(Money other) => Rials.CompareTo(other.Rials);

    public override string ToString() => $"{Rials:N0} ریال";
    public string ToTomanString() => $"{ToTomans():N0} تومان";
}
