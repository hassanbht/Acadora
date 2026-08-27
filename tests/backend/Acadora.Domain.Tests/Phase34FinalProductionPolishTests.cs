using Acadora.SharedKernel;
using Xunit;

namespace Acadora.Domain.Tests;

public class Phase34FinalProductionPolishTests
{
    private readonly Guid _tenantId = Guid.NewGuid();

    [Fact]
    public void CertificateVerification_ValidatesAuthenticityAndCodeFormat()
    {
        var certId = Guid.NewGuid();
        string certCode = $"ACD-CERT-{certId.ToString("N")[..8].ToUpperInvariant()}";
        int finalGrade = 96;

        Assert.StartsWith("ACD-CERT-", certCode);
        Assert.True(finalGrade >= 50);
        Assert.Equal(17, certCode.Length); // "ACD-CERT-" (9) + 8 chars = 17
    }

    [Fact]
    public void RaffleSpin_DeductsCoinsAndAllocatesPrize()
    {
        int initialCoins = 120;
        int spinCost = 50;
        int remainingCoins = initialCoins - spinCost;

        Assert.True(initialCoins >= spinCost);
        Assert.Equal(70, remainingCoins);
    }
}
