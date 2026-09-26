namespace Acadora.Modules.Finance.Domain.Gateways;

/// <summary>
/// Cryptographic protection for tenant-owned payment gateway credentials (AES-256-GCM).
/// Raw credentials are never stored in plaintext or logged.
/// </summary>
public interface IPaymentCredentialProtector
{
    string Protect(string plaintext);
    string? Unprotect(string ciphertext);
}
