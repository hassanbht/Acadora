using System.Security.Cryptography;
using System.Text;
using Acadora.Modules.Finance.Domain.Gateways;
using Microsoft.Extensions.Configuration;

namespace Acadora.Infrastructure.Services;

/// <summary>
/// AES-256-GCM encryption provider for per-tenant payment gateway secrets.
/// Phase 7: the master key comes only from <c>PaymentGateway:EncryptionKey</c> (SHA-256 derived to 256 bits). There is
/// no built-in default any more — the Phase 5 fallback literal was committed to the repository, so anything encrypted
/// with it must be treated as exposed. <c>PaymentGateway:PreviousEncryptionKey</c> (optional) is accepted for
/// decryption only, so the key can be rotated: new values are always written with the current key and re-saving a
/// configuration re-encrypts it (docs/operations-runbook.md §Gateway credential rotation).
/// </summary>
public sealed class PaymentCredentialProtector : IPaymentCredentialProtector
{
    public const string KeySetting = "PaymentGateway:EncryptionKey";
    public const string PreviousKeySetting = "PaymentGateway:PreviousEncryptionKey";

    private readonly byte[] _key;
    private readonly byte[]? _previousKey;

    public PaymentCredentialProtector(IConfiguration configuration)
        : this(configuration[KeySetting] ?? throw new InvalidOperationException(
                   $"Required secret '{KeySetting}' is not configured (environment variable 'PaymentGateway__EncryptionKey')."),
               configuration[PreviousKeySetting])
    {
    }

    public PaymentCredentialProtector(string rawKey, string? previousRawKey = null)
    {
        if (string.IsNullOrWhiteSpace(rawKey))
            throw new InvalidOperationException($"'{KeySetting}' must not be empty.");
        _key = SHA256.HashData(Encoding.UTF8.GetBytes(rawKey));
        _previousKey = string.IsNullOrWhiteSpace(previousRawKey) ? null : SHA256.HashData(Encoding.UTF8.GetBytes(previousRawKey));
    }

    public PaymentCredentialProtector(byte[] key256Bit)
    {
        _key = key256Bit.Length == 32 ? (byte[])key256Bit.Clone() : SHA256.HashData(key256Bit);
    }

    public string Protect(string plaintext)
    {
        if (string.IsNullOrEmpty(plaintext)) return string.Empty;

        var plainBytes = Encoding.UTF8.GetBytes(plaintext);
        var nonce = new byte[AesGcm.NonceByteSizes.MaxSize]; // 12 bytes
        RandomNumberGenerator.Fill(nonce);

        var tag = new byte[AesGcm.TagByteSizes.MaxSize]; // 16 bytes
        var ciphertext = new byte[plainBytes.Length];

        using var aesGcm = new AesGcm(_key, AesGcm.TagByteSizes.MaxSize);
        aesGcm.Encrypt(nonce, plainBytes, ciphertext, tag);

        // Layout: Nonce (12) + Tag (16) + Ciphertext (N)
        var combined = new byte[nonce.Length + tag.Length + ciphertext.Length];
        Buffer.BlockCopy(nonce, 0, combined, 0, nonce.Length);
        Buffer.BlockCopy(tag, 0, combined, nonce.Length, tag.Length);
        Buffer.BlockCopy(ciphertext, 0, combined, nonce.Length + tag.Length, ciphertext.Length);

        return Convert.ToBase64String(combined);
    }

    public string? Unprotect(string ciphertext)
    {
        if (string.IsNullOrWhiteSpace(ciphertext)) return null;

        try
        {
            var combined = Convert.FromBase64String(ciphertext.Trim());
            var nonceLen = AesGcm.NonceByteSizes.MaxSize;
            var tagLen = AesGcm.TagByteSizes.MaxSize;
            if (combined.Length < nonceLen + tagLen) return null;

            var nonce = new byte[nonceLen];
            var tag = new byte[tagLen];
            var cipherLen = combined.Length - nonceLen - tagLen;
            var cipher = new byte[cipherLen];

            Buffer.BlockCopy(combined, 0, nonce, 0, nonceLen);
            Buffer.BlockCopy(combined, nonceLen, tag, 0, tagLen);
            Buffer.BlockCopy(combined, nonceLen + tagLen, cipher, 0, cipherLen);

            return TryDecrypt(_key, nonce, cipher, tag)
                ?? (_previousKey != null ? TryDecrypt(_previousKey, nonce, cipher, tag) : null);
        }
        catch (FormatException)
        {
            return null;
        }
    }

    private static string? TryDecrypt(byte[] key, byte[] nonce, byte[] cipher, byte[] tag)
    {
        try
        {
            var plainBytes = new byte[cipher.Length];
            using var aesGcm = new AesGcm(key, AesGcm.TagByteSizes.MaxSize);
            aesGcm.Decrypt(nonce, cipher, tag, plainBytes);
            return Encoding.UTF8.GetString(plainBytes);
        }
        catch (CryptographicException)
        {
            return null;
        }
    }
}
