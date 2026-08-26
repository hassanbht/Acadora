using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class PkiSignedDocumentToken : AggregateRoot<Guid>
{
    public Guid DocumentId { get; private set; }
    public string DocumentContentHash { get; private set; } = string.Empty;
    public string SignatureBase64 { get; private set; } = string.Empty;
    public string KeyAlgorithm { get; private set; } = "RSA-SHA256";
    public DateTime SignedAtUtc { get; private set; }

    private PkiSignedDocumentToken() { }

    public static PkiSignedDocumentToken Create(
        Guid tenantId,
        Guid documentId,
        string documentContentHash,
        string signatureBase64,
        string keyAlgorithm = "RSA-SHA256")
    {
        return new PkiSignedDocumentToken
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            DocumentId = documentId,
            DocumentContentHash = documentContentHash,
            SignatureBase64 = signatureBase64,
            KeyAlgorithm = keyAlgorithm,
            SignedAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow
        };
    }
}

public sealed record PkiSignatureResult(
    string ContentSha256Hash,
    string SignatureBase64);

public sealed class PkiSignatureBridge
{
    public PkiSignatureResult SignDocument(string content, RSA rsaPrivateKey)
    {
        var contentBytes = Encoding.UTF8.GetBytes(content);
        var hashBytes = SHA256.HashData(contentBytes);
        var hashHex = Convert.ToHexString(hashBytes).ToLowerInvariant();

        var signatureBytes = rsaPrivateKey.SignHash(hashBytes, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        var signatureBase64 = Convert.ToBase64String(signatureBytes);

        return new PkiSignatureResult(hashHex, signatureBase64);
    }

    public bool VerifySignature(string content, string signatureBase64, RSA rsaPublicKey)
    {
        try
        {
            var contentBytes = Encoding.UTF8.GetBytes(content);
            var hashBytes = SHA256.HashData(contentBytes);
            var signatureBytes = Convert.FromBase64String(signatureBase64);

            return rsaPublicKey.VerifyHash(hashBytes, signatureBytes, HashAlgorithmName.SHA256, RSASignaturePadding.Pkcs1);
        }
        catch
        {
            return false;
        }
    }
}
