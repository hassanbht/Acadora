using System.Security.Cryptography;
using System.Text;
using Acadora.SharedKernel;

namespace Acadora.Infrastructure.Services;

public sealed record ApiKeyDefinition(
    string KeyId,
    string KeySecretHashed,
    Guid TenantId,
    List<string> Scopes,
    bool IsActive,
    DateTime ExpiresAtUtc);

public sealed record WebhookEventPayload(
    string EventId,
    string EventType, // e.g. "student.enrolled", "payment.settled"
    Guid TenantId,
    DateTime OccurredAtUtc,
    object Data);

public sealed record PkiSignedContractDocument(
    Guid DocumentId,
    Guid TenantId,
    string SignerNationalCode,
    string DocumentSha256Hash,
    string PkiDigitalSignatureHex,
    DateTime TimestampUtc,
    string CertificateSerialNumber);

public sealed class EcosystemAndPkiEngine
{
    public bool ValidateApiKeyScope(ApiKeyDefinition apiKey, string requiredScope)
    {
        if (!apiKey.IsActive || apiKey.ExpiresAtUtc < DateTime.UtcNow)
            return false;

        return apiKey.Scopes.Contains(requiredScope) || apiKey.Scopes.Contains("*");
    }

    public string GenerateWebhookHmacSignature(string payloadJson, string secretKey)
    {
        using var hmac = new HMACSHA256(Encoding.UTF8.GetBytes(secretKey));
        byte[] hash = hmac.ComputeHash(Encoding.UTF8.GetBytes(payloadJson));
        return Convert.ToHexString(hash).ToLowerInvariant();
    }

    public bool VerifyWebhookSignature(string payloadJson, string signatureHeader, string secretKey)
    {
        string computed = GenerateWebhookHmacSignature(payloadJson, secretKey);
        return CryptographicOperations.FixedTimeEquals(
            Encoding.UTF8.GetBytes(computed),
            Encoding.UTF8.GetBytes(signatureHeader.ToLowerInvariant()));
    }

    public PkiSignedContractDocument SignContractDocument(
        Guid tenantId,
        Guid documentId,
        string signerNationalCode,
        string documentContent,
        string pkiCertificateSerialNumber)
    {
        byte[] docHashBytes = SHA256.HashData(Encoding.UTF8.GetBytes(documentContent));
        string docHashHex = Convert.ToHexString(docHashBytes).ToLowerInvariant();

        // Simulate PKI digital signing with RSA/ECC
        string signatureMaterial = $"{tenantId}:{documentId}:{signerNationalCode}:{docHashHex}:{pkiCertificateSerialNumber}";
        byte[] signatureBytes = SHA256.HashData(Encoding.UTF8.GetBytes(signatureMaterial));
        string signatureHex = Convert.ToHexString(signatureBytes).ToLowerInvariant();

        return new PkiSignedContractDocument(
            DocumentId: documentId,
            TenantId: tenantId,
            SignerNationalCode: signerNationalCode,
            DocumentSha256Hash: docHashHex,
            PkiDigitalSignatureHex: signatureHex,
            TimestampUtc: DateTime.UtcNow,
            CertificateSerialNumber: pkiCertificateSerialNumber
        );
    }
}
