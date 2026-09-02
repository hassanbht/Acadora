using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public sealed class OtpChallenge : Entity<Guid>
{
    private const int MaxAttempts = 5;

    public string Phone { get; private set; } = string.Empty;
    public string CodeHash { get; private set; } = string.Empty;
    public DateTime ExpiresAtUtc { get; private set; }
    public int Attempts { get; private set; }
    public DateTime? ConsumedAtUtc { get; private set; }

    private OtpChallenge() { }

    public static OtpChallenge Create(string phone, string codeHash, DateTime nowUtc, int ttlSeconds = 300)
    {
        return new OtpChallenge
        {
            Id = Guid.NewGuid(),
            Phone = phone,
            CodeHash = codeHash,
            ExpiresAtUtc = nowUtc.AddSeconds(ttlSeconds),
            Attempts = 0,
            CreatedAtUtc = nowUtc
        };
    }

    public Result VerifyAndConsume(string code, IPasswordHasher hasher, DateTime nowUtc)
    {
        if (ConsumedAtUtc.HasValue)
            return Error.Validation("otp.already_used", "این کد قبلاً استفاده شده است");
        if (nowUtc > ExpiresAtUtc)
            return Error.Validation("otp.expired", "کد تایید منقضی شده است");
        if (Attempts >= MaxAttempts)
            return Error.Validation("otp.too_many_attempts", "تعداد تلاش‌های مجاز برای این کد به پایان رسید");

        Attempts++;

        if (!hasher.VerifyPassword(code, CodeHash))
            return Error.Validation("otp.invalid_code", "کد تایید نادرست است");

        ConsumedAtUtc = nowUtc;
        return Result.Success();
    }
}
