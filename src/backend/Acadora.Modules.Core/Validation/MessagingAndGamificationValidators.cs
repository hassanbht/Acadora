using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record SendChatMessageRequestDto(
    Guid RecipientUserId,
    string Content);

public sealed record SettleInterBranchRevenueRequestDto(
    Guid SourceBranchId,
    Guid HostBranchId,
    long TotalRevenueRials,
    decimal HostSharePercentage);

public sealed record AwardGamificationPointsRequestDto(
    Guid StudentPersonId,
    int Points,
    string Reason);

public sealed record RedeemGamificationRewardRequestDto(
    Guid StudentPersonId,
    Guid RewardItemId);

public sealed class SendChatMessageRequestValidator : AbstractValidator<SendChatMessageRequestDto>
{
    public SendChatMessageRequestValidator()
    {
        RuleFor(x => x.RecipientUserId).NotEmpty().WithMessage("شناسه گیرنده پیام الزامی است");
        RuleFor(x => x.Content).NotEmpty().WithMessage("متن پیام نمی‌تواند خالی باشد");
    }
}

public sealed class SettleInterBranchRevenueRequestValidator : AbstractValidator<SettleInterBranchRevenueRequestDto>
{
    public SettleInterBranchRevenueRequestValidator()
    {
        RuleFor(x => x.SourceBranchId).NotEmpty().WithMessage("شعبه مبدا الزامی است");
        RuleFor(x => x.HostBranchId).NotEmpty().WithMessage("شعبه میزبان الزامی است");
        RuleFor(x => x.TotalRevenueRials).GreaterThan(0).WithMessage("مبلغ کل درآمد باید بیشتر از صفر باشد");
        RuleFor(x => x.HostSharePercentage).InclusiveBetween(0.01m, 0.99m).WithMessage("درصد سهم شعبه میزبان باید بین ۱ تا ۹۹ درصد باشد");
    }
}
