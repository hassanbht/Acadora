using System.Security.Cryptography;
using System.Text;
using Acadora.Modules.Finance.Domain.Gateways;
using Microsoft.Extensions.Configuration;

namespace Acadora.Infrastructure.Services;

/// <summary>
/// AES-256-GCM encryption provider for per-tenant payment gateway secrets.
/// Reads master key from <c>PaymentGateway:EncryptionKey</c> (SHA-256 derived for 256-bit key size).
/// </summary>
public sealed class PaymentCredentialProtector : IPaymentCredentialProtector
{
    private readonly byte[] _key;

    public PaymentCredentialProtector(IConfiguration configuration)
    {
        var rawKey = configuration["PaymentGateway:EncryptionKey"] ?? "Acadora_Phase5_Default_Payment_Secret_Key_2026";
        _key = SHA256.HashData(Encoding.UTF8.GetBytes(rawKey));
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

            var plainBytes = new byte[cipherLen];
            using var aesGcm = new AesGcm(_key, AesGcm.TagByteSizes.MaxSize);
            aesGcm.Decrypt(nonce, cipher, tag, plainBytes);

            return Encoding.UTF8.GetString(plainBytes);
        }
        catch (CryptographicException)
        {
            return null;
        }
        catch (FormatException)
        {
            return null;
        }
    }
}
