using Acadora.Modules.Core.Domain;
using FluentValidation;

namespace Acadora.Modules.Core.Validation;

public sealed record PushSyncCommandsRequestDto(
    string DeviceId,
    List<SyncCommandEnvelopeDto> Commands);

public sealed record SyncCommandEnvelopeDto(
    Guid CommandId,
    string CommandType,
    Guid? AggregateId,
    string PayloadJson,
    DateTime ClientCreatedAtUtc,
    string DeviceId,
    int BaseVersion = 1,
    int AttemptsCount = 0);

public sealed record PullSyncChangesRequestDto(
    long Cursor = 0,
    int Limit = 50);

public sealed class PushSyncCommandsRequestValidator : AbstractValidator<PushSyncCommandsRequestDto>
{
    public PushSyncCommandsRequestValidator()
    {
        RuleFor(x => x.DeviceId).NotEmpty().WithMessage("شناسه دستگاه الزامی است");
        RuleFor(x => x.Commands).NotNull().WithMessage("لیست دستورات نمی‌تواند خالی باشد");
    }
}
