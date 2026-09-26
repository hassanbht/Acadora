using System.Text.Json;
using Acadora.SharedKernel;

namespace Acadora.Modules.Core.Domain;

public enum RegistrationFieldType
{
    Text = 1,
    TextArea = 2,
    Number = 3,
    Select = 4,
    MultiSelect = 5,
    Checkbox = 6,
    JalaliDate = 7,
    File = 8,
    Signature = 9
}

/// <summary>Phase 3 registration state machine (DFS §16.2 + Waitlisted). Transitions: RegistrationApplication.CanTransition.</summary>
public enum RegistrationApplicationStatus
{
    Draft = 1,
    PendingApproval = 2,
    PendingPayment = 3,
    Approved = 4,
    Rejected = 5,
    Cancelled = 6,
    Waitlisted = 7
}

public sealed class RegistrationFieldDefinition : AggregateRoot<Guid>
{
    public string FieldKey { get; private set; } = string.Empty;
    public string SectionKey { get; private set; } = "student_basic";
    public RegistrationFieldType FieldType { get; private set; } = RegistrationFieldType.Text;
    public string LabelFa { get; private set; } = string.Empty;
    public string? LabelEn { get; private set; }
    public string? PlaceholderFa { get; private set; }
    public bool IsStandard { get; private set; } = false;
    public bool IsEnabled { get; private set; } = true;
    public bool IsRequired { get; private set; } = false;
    public int SortOrder { get; private set; } = 0;
    public string OptionsJson { get; private set; } = "[]";
    public string ValidationRulesJson { get; private set; } = "{}";
    public string VisibilityConditionJson { get; private set; } = "{}";

    private RegistrationFieldDefinition() { }

    public static Result<RegistrationFieldDefinition> Create(
        Guid tenantId,
        string fieldKey,
        string sectionKey,
        RegistrationFieldType fieldType,
        string labelFa,
        string? labelEn = null,
        string? placeholderFa = null,
        bool isStandard = false,
        bool isEnabled = true,
        bool isRequired = false,
        int sortOrder = 0,
        string? optionsJson = null,
        string? validationRulesJson = null,
        string? visibilityConditionJson = null)
    {
        if (string.IsNullOrWhiteSpace(fieldKey))
            return Error.Validation("registration_field.key_empty", "کلید شناسه فیلد الزامی است");
        if (string.IsNullOrWhiteSpace(labelFa))
            return Error.Validation("registration_field.label_empty", "برچسب فارسی فیلد الزامی است");

        return new RegistrationFieldDefinition
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            FieldKey = fieldKey.Trim().ToLowerInvariant(),
            SectionKey = string.IsNullOrWhiteSpace(sectionKey) ? "student_basic" : sectionKey.Trim().ToLowerInvariant(),
            FieldType = fieldType,
            LabelFa = labelFa.Trim(),
            LabelEn = labelEn?.Trim(),
            PlaceholderFa = placeholderFa?.Trim(),
            IsStandard = isStandard,
            IsEnabled = isEnabled,
            IsRequired = isRequired,
            SortOrder = sortOrder,
            OptionsJson = optionsJson ?? "[]",
            ValidationRulesJson = validationRulesJson ?? "{}",
            VisibilityConditionJson = visibilityConditionJson ?? "{}",
            CreatedAtUtc = DateTime.UtcNow
        };
    }

    public void UpdateConfiguration(
        bool isEnabled,
        bool isRequired,
        int sortOrder,
        string? labelFa = null,
        string? placeholderFa = null,
        string? optionsJson = null,
        string? validationRulesJson = null)
    {
        IsEnabled = isEnabled;
        IsRequired = isRequired;
        SortOrder = sortOrder;
        if (!string.IsNullOrWhiteSpace(labelFa))
            LabelFa = labelFa.Trim();
        if (placeholderFa is not null)
            PlaceholderFa = placeholderFa.Trim();
        if (optionsJson is not null)
            OptionsJson = optionsJson;
        if (validationRulesJson is not null)
            ValidationRulesJson = validationRulesJson;
        UpdatedAtUtc = DateTime.UtcNow;
    }
}

/// <summary>
/// Phase 3 — the persisted Registration aggregate (DFS §16 "Registration ≠ Enrollment"). A registration is the
/// commercial request of one student for one class; the <c>Enrollment</c> (confirmed participation) is created only
/// when the registration reaches <see cref="RegistrationApplicationStatus.Approved"/>. The aggregate keeps an immutable
/// snapshot of what was sold (catalog titles, teacher, branch, server-calculated price breakdown and discount) so later
/// catalog/price/teacher/schedule changes never rewrite history. Every transition is explicit (see
/// <see cref="CanTransition"/>) and appended to <see cref="HistoryJson"/>; the entity is also covered by the audit
/// interceptor. Documented in docs/registration-domain-decision.md.
/// </summary>
public sealed class RegistrationApplication : AggregateRoot<Guid>
{
    private static readonly Dictionary<RegistrationApplicationStatus, RegistrationApplicationStatus[]> Transitions = new()
    {
        [RegistrationApplicationStatus.Draft] = [RegistrationApplicationStatus.PendingApproval, RegistrationApplicationStatus.PendingPayment, RegistrationApplicationStatus.Approved, RegistrationApplicationStatus.Waitlisted, RegistrationApplicationStatus.Rejected, RegistrationApplicationStatus.Cancelled],
        [RegistrationApplicationStatus.Waitlisted] = [RegistrationApplicationStatus.PendingApproval, RegistrationApplicationStatus.PendingPayment, RegistrationApplicationStatus.Approved, RegistrationApplicationStatus.Cancelled],
        [RegistrationApplicationStatus.PendingApproval] = [RegistrationApplicationStatus.PendingPayment, RegistrationApplicationStatus.Approved, RegistrationApplicationStatus.Rejected, RegistrationApplicationStatus.Cancelled],
        [RegistrationApplicationStatus.PendingPayment] = [RegistrationApplicationStatus.Approved, RegistrationApplicationStatus.Cancelled],
        [RegistrationApplicationStatus.Approved] = [],
        [RegistrationApplicationStatus.Rejected] = [],
        [RegistrationApplicationStatus.Cancelled] = []
    };

    /// <summary>Statuses that hold a seat in the class (counted by capacity) until an Enrollment exists.</summary>
    public static readonly RegistrationApplicationStatus[] SeatHoldingStatuses =
        [RegistrationApplicationStatus.PendingApproval, RegistrationApplicationStatus.PendingPayment];

    /// <summary>Open (not terminal, not yet enrolled) statuses — at most one per (student, class) at a time.</summary>
    public static readonly RegistrationApplicationStatus[] OpenStatuses =
        [RegistrationApplicationStatus.Draft, RegistrationApplicationStatus.Waitlisted, RegistrationApplicationStatus.PendingApproval, RegistrationApplicationStatus.PendingPayment];

    public string ApplicationNumber { get; private set; } = string.Empty;
    public Guid StudentPersonId { get; private set; }
    public Guid? GuardianPersonId { get; private set; }
    public RegistrationChannel Channel { get; private set; } = RegistrationChannel.Staff;
    public Guid InitiatedByUserId { get; private set; }

    // Commercial context (snapshot at creation; the class is the seat, the branch is the revenue attribution).
    public Guid BranchId { get; private set; }
    public Guid CourseId { get; private set; }
    public Guid CourseLevelId { get; private set; }
    public Guid? CourseOfferingId { get; private set; }
    public Guid ClassGroupId { get; private set; }
    public Guid? TeacherPersonId { get; private set; }
    public string CourseTitle { get; private set; } = string.Empty;
    public string LevelTitle { get; private set; } = string.Empty;
    public string ClassTitle { get; private set; } = string.Empty;

    // Server-calculated price snapshot (never taken from the client).
    public Money BasePrice { get; private set; } = Money.Zero;
    public Money RegistrationFee { get; private set; } = Money.Zero;
    public Money MaterialFee { get; private set; } = Money.Zero;
    /// <summary>Subtotal before discount (base + registration fee + material fee).</summary>
    public Money TotalAmount { get; private set; } = Money.Zero;
    public Money DiscountAmount { get; private set; } = Money.Zero;
    public Money FinalAmount { get; private set; } = Money.Zero;
    public RegistrationDiscountKind DiscountKind { get; private set; } = RegistrationDiscountKind.None;
    public Guid? CouponId { get; private set; }
    public string? CouponCode { get; private set; }
    public string? DiscountReason { get; private set; }
    public Guid? DiscountAuthorizedByUserId { get; private set; }
    public RegistrationPaymentPlan PaymentPlan { get; private set; } = RegistrationPaymentPlan.Full;
    public int InstallmentCount { get; private set; } = 1;
    /// <summary>Phase 4 discount snapshot: the rule value used (e.g. 10 for a 10% sibling rule) and its source
    /// (sibling person ids, referral code id, …) — later rule changes never rewrite this.</summary>
    public decimal? DiscountPercent { get; private set; }
    public string? DiscountSource { get; private set; }

    /// <summary>
    /// Phase 4 (family billing): the person financially responsible for this registration's invoice. <c>null</c> =
    /// the student pays (individual billing). Set once at submit from the caller/scope, never changed afterwards;
    /// the invoice's BillingAccount is the payer's account, so historical payer information stays stable.
    /// </summary>
    public Guid? PayerPersonId { get; private set; }
    /// <summary>Phase 4: the digital contract generated for this registration (null when no contract is required).</summary>
    public Guid? ContractId { get; private set; }

    public RegistrationApplicationStatus Status { get; private set; } = RegistrationApplicationStatus.Draft;
    public Guid? InvoiceId { get; private set; }
    public Guid? EnrollmentId { get; private set; }
    public Guid? WaitlistEntryId { get; private set; }
    public Guid? PlacementTestId { get; private set; }

    /// <summary>Client-supplied Idempotency-Key (unique per tenant) and a hash of the request it was first used with.</summary>
    public string IdempotencyKey { get; private set; } = string.Empty;
    public string RequestHash { get; private set; } = string.Empty;

    public string CustomValuesJson { get; private set; } = "{}";
    public string? SignatureHash { get; private set; }
    public string? Notes { get; private set; }
    public string? StatusReason { get; private set; }
    public DateTime? SubmittedAtUtc { get; private set; }
    public Guid? ReviewedBy { get; private set; }
    public DateTime? ReviewedAtUtc { get; private set; }
    public DateTime? ApprovedAtUtc { get; private set; }
    public DateTime? CancelledAtUtc { get; private set; }
    /// <summary>Append-only JSON list of <see cref="RegistrationHistoryEntry"/>.</summary>
    public string HistoryJson { get; private set; } = "[]";

    private RegistrationApplication() { }

    public static bool CanTransition(RegistrationApplicationStatus from, RegistrationApplicationStatus to) =>
        Transitions.TryGetValue(from, out var allowed) && allowed.Contains(to);

    public static Result<RegistrationApplication> Create(
        Guid tenantId,
        string applicationNumber,
        Guid studentPersonId,
        RegistrationChannel channel,
        Guid initiatedByUserId,
        Guid? guardianPersonId,
        RegistrationCatalogSnapshot catalog,
        RegistrationPriceSnapshot price,
        string idempotencyKey,
        string requestHash,
        DateTime utcNow,
        string? notes = null,
        Guid? payerPersonId = null)
    {
        if (string.IsNullOrWhiteSpace(applicationNumber))
            return Error.Validation("registration.number_empty", "شماره ثبت‌نام الزامی است");
        if (studentPersonId == Guid.Empty)
            return Error.Validation("registration.student_required", "هنرجو الزامی است");
        if (catalog.ClassGroupId == Guid.Empty || catalog.BranchId == Guid.Empty)
            return Error.Validation("registration.class_required", "کلاس الزامی است");
        if (string.IsNullOrWhiteSpace(idempotencyKey) || idempotencyKey.Trim().Length > 128)
            return Error.Validation("registration.idempotency_key_required", "کلید Idempotency-Key الزامی است");
        if (price.Discount > price.Subtotal)
            return Error.Validation("registration.discount_exceeds_total", "تخفیف نمی‌تواند از مبلغ کل بیشتر باشد");
        if (price.Plan == RegistrationPaymentPlan.Installments && price.InstallmentCount < 2)
            return Error.Validation("registration.installment_count_invalid", "تعداد اقساط نامعتبر است");

        var registration = new RegistrationApplication
        {
            Id = Guid.NewGuid(),
            TenantId = tenantId,
            ApplicationNumber = applicationNumber.Trim(),
            StudentPersonId = studentPersonId,
            GuardianPersonId = guardianPersonId,
            Channel = channel,
            InitiatedByUserId = initiatedByUserId,
            BranchId = catalog.BranchId,
            CourseId = catalog.CourseId,
            CourseLevelId = catalog.CourseLevelId,
            CourseOfferingId = catalog.CourseOfferingId,
            ClassGroupId = catalog.ClassGroupId,
            TeacherPersonId = catalog.TeacherPersonId,
            CourseTitle = catalog.CourseTitle,
            LevelTitle = catalog.LevelTitle,
            ClassTitle = catalog.ClassTitle,
            PlacementTestId = catalog.PlacementTestId,
            BasePrice = price.BasePrice,
            RegistrationFee = price.RegistrationFee,
            MaterialFee = price.MaterialFee,
            TotalAmount = price.Subtotal,
            DiscountAmount = price.Discount,
            FinalAmount = price.Subtotal - price.Discount,
            DiscountKind = price.DiscountKind,
            CouponId = price.CouponId,
            CouponCode = price.CouponCode,
            DiscountReason = price.DiscountReason?.Trim(),
            DiscountAuthorizedByUserId = price.DiscountAuthorizedByUserId,
            DiscountPercent = price.DiscountPercent,
            DiscountSource = price.DiscountSource,
            PayerPersonId = payerPersonId == studentPersonId ? null : payerPersonId,
            PaymentPlan = price.Plan,
            InstallmentCount = price.Plan == RegistrationPaymentPlan.Installments ? price.InstallmentCount : 1,
            Status = RegistrationApplicationStatus.Draft,
            IdempotencyKey = idempotencyKey.Trim(),
            RequestHash = requestHash,
            Notes = notes?.Trim(),
            SubmittedAtUtc = utcNow,
            CreatedAtUtc = utcNow
        };
        registration.AppendHistory(utcNow, initiatedByUserId, null, RegistrationApplicationStatus.Draft, "created");
        return registration;
    }

    /// <summary>Class full → the request waits on the (single) class waitlist; no invoice, no enrollment.</summary>
    public Result MarkWaitlisted(Guid waitlistEntryId, Guid actorUserId, DateTime utcNow)
    {
        var moved = Move(RegistrationApplicationStatus.Waitlisted, actorUserId, utcNow, "class_full");
        if (moved.IsFailure) return moved;
        WaitlistEntryId = waitlistEntryId;
        return Result.Success();
    }

    public Result SendForApproval(Guid actorUserId, DateTime utcNow) =>
        Move(RegistrationApplicationStatus.PendingApproval, actorUserId, utcNow, "approval_required");

    public Result AwaitPayment(Guid invoiceId, Guid actorUserId, DateTime utcNow)
    {
        if (invoiceId == Guid.Empty)
            return Error.Validation("registration.invoice_required", "فاکتور الزامی است");
        var moved = Move(RegistrationApplicationStatus.PendingPayment, actorUserId, utcNow, "invoice_issued");
        if (moved.IsFailure) return moved;
        InvoiceId = invoiceId;
        return Result.Success();
    }

    /// <summary>
    /// Phase 4: nothing is due (free, or already covered) but the registration's contract is not signed yet — the
    /// registration waits in PendingPayment ("pending completion") without an invoice until the signature arrives.
    /// </summary>
    public Result AwaitContract(Guid actorUserId, DateTime utcNow) =>
        Move(RegistrationApplicationStatus.PendingPayment, actorUserId, utcNow, "contract_signature_required");

    /// <summary>Records the reviewer of a PendingApproval registration (the next state is set by the workflow).</summary>
    public void RecordReview(Guid reviewerUserId, DateTime utcNow)
    {
        ReviewedBy = reviewerUserId;
        ReviewedAtUtc = utcNow;
    }

    public Result Approve(Guid enrollmentId, Guid? invoiceId, Guid actorUserId, DateTime utcNow, string reason)
    {
        if (enrollmentId == Guid.Empty)
            return Error.Validation("registration.enrollment_required", "ثبت‌نام قطعی (Enrollment) الزامی است");
        var moved = Move(RegistrationApplicationStatus.Approved, actorUserId, utcNow, reason);
        if (moved.IsFailure) return moved;
        EnrollmentId = enrollmentId;
        if (invoiceId.HasValue) InvoiceId = invoiceId;
        ApprovedAtUtc = utcNow;
        return Result.Success();
    }

    public Result Reject(Guid reviewerUserId, string reason, DateTime utcNow)
    {
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("registration.reason_required", "ثبت دلیل الزامی است");
        var moved = Move(RegistrationApplicationStatus.Rejected, reviewerUserId, utcNow, reason.Trim());
        if (moved.IsFailure) return moved;
        ReviewedBy = reviewerUserId;
        ReviewedAtUtc = utcNow;
        StatusReason = reason.Trim();
        return Result.Success();
    }

    public Result Cancel(Guid actorUserId, string reason, DateTime utcNow)
    {
        if (string.IsNullOrWhiteSpace(reason))
            return Error.Validation("registration.reason_required", "ثبت دلیل الزامی است");
        var moved = Move(RegistrationApplicationStatus.Cancelled, actorUserId, utcNow, reason.Trim());
        if (moved.IsFailure) return moved;
        CancelledAtUtc = utcNow;
        StatusReason = reason.Trim();
        return Result.Success();
    }

    public Result LinkContract(Guid contractId)
    {
        if (contractId == Guid.Empty)
            return Error.Validation("registration.contract_required", "قرارداد الزامی است");
        if (ContractId.HasValue && ContractId != contractId)
            return Error.Conflict("registration.contract_already_linked", "برای این ثبت‌نام قبلاً قرارداد صادر شده است");
        ContractId = contractId;
        return Result.Success();
    }

    public bool IsTerminal => Status is RegistrationApplicationStatus.Cancelled or RegistrationApplicationStatus.Rejected;

    /// <summary>Phase 4 (edit): administrative notes may change in any non-terminal state; audited in the history.</summary>
    public Result UpdateNotes(string? notes, Guid actorUserId, DateTime utcNow)
    {
        if (IsTerminal)
            return Error.Conflict("registration.not_editable", "ثبت‌نام لغو یا ردشده قابل ویرایش نیست");
        var next = string.IsNullOrWhiteSpace(notes) ? null : notes.Trim();
        if (next is { Length: > 2000 })
            return Error.Validation("registration.notes_too_long", "توضیحات حداکثر ۲۰۰۰ نویسه است");
        if (next == Notes) return Result.Success();
        Notes = next;
        UpdatedAtUtc = utcNow;
        AppendHistory(utcNow, actorUserId, Status, Status, "notes_updated");
        return Result.Success();
    }

    /// <summary>
    /// Phase 4 (edit): the payment plan (and therefore the server-recalculated price snapshot) may change only while
    /// no invoice exists (Waitlisted / PendingApproval). After an invoice is issued, price, discount and plan are
    /// immutable — a correction is a cancellation and a new registration.
    /// </summary>
    public Result ChangePricing(RegistrationPriceSnapshot price, Guid actorUserId, DateTime utcNow)
    {
        if (InvoiceId.HasValue || Status is not (RegistrationApplicationStatus.PendingApproval or RegistrationApplicationStatus.Waitlisted))
            return Error.Conflict("registration.not_editable", "پس از صدور فاکتور، قیمت و روش پرداخت ثبت‌نام قابل تغییر نیست");
        if (price.Discount > price.Subtotal)
            return Error.Validation("registration.discount_exceeds_total", "تخفیف نمی‌تواند از مبلغ کل بیشتر باشد");
        var before = $"{PaymentPlan}/{InstallmentCount}/{FinalAmount.Rials}";
        BasePrice = price.BasePrice;
        RegistrationFee = price.RegistrationFee;
        MaterialFee = price.MaterialFee;
        TotalAmount = price.Subtotal;
        DiscountAmount = price.Discount;
        FinalAmount = price.Subtotal - price.Discount;
        DiscountKind = price.DiscountKind;
        CouponId = price.CouponId;
        CouponCode = price.CouponCode;
        DiscountReason = price.DiscountReason?.Trim();
        DiscountAuthorizedByUserId = price.DiscountAuthorizedByUserId;
        DiscountPercent = price.DiscountPercent;
        DiscountSource = price.DiscountSource;
        PaymentPlan = price.Plan;
        InstallmentCount = price.Plan == RegistrationPaymentPlan.Installments ? price.InstallmentCount : 1;
        UpdatedAtUtc = utcNow;
        AppendHistory(utcNow, actorUserId, Status, Status, $"pricing_changed:{before}->{PaymentPlan}/{InstallmentCount}/{FinalAmount.Rials}");
        return Result.Success();
    }

    /// <summary>Appends a non-transition event (e.g. "payment_linked") to the history.</summary>
    public void RecordEvent(Guid? actorUserId, DateTime utcNow, string note) =>
        AppendHistory(utcNow, actorUserId, Status, Status, note);

    public IReadOnlyList<RegistrationHistoryEntry> History() =>
        JsonSerializer.Deserialize<List<RegistrationHistoryEntry>>(HistoryJson) ?? new List<RegistrationHistoryEntry>();

    private Result Move(RegistrationApplicationStatus to, Guid actorUserId, DateTime utcNow, string note)
    {
        if (!CanTransition(Status, to))
            return Error.Conflict("registration.invalid_transition", $"تغییر وضعیت ثبت‌نام از {Status} به {to} مجاز نیست");
        var from = Status;
        Status = to;
        UpdatedAtUtc = utcNow;
        AppendHistory(utcNow, actorUserId, from, to, note);
        return Result.Success();
    }

    private void AppendHistory(DateTime utcNow, Guid? actorUserId, RegistrationApplicationStatus? from, RegistrationApplicationStatus to, string note)
    {
        var list = History().ToList();
        list.Add(new RegistrationHistoryEntry(utcNow, actorUserId, from?.ToString(), to.ToString(), note));
        HistoryJson = JsonSerializer.Serialize(list);
    }
}

public enum RegistrationChannel
{
    Staff = 1,
    Student = 2,
    Guardian = 3
}

public enum RegistrationDiscountKind
{
    None = 0,
    Coupon = 1,
    Manual = 2,
    /// <summary>Phase 4: automatic sibling discount (siblings = students sharing a financially linked guardian).</summary>
    Sibling = 3,
    /// <summary>Phase 4: referral code of an existing family, validated and usage-locked on the server.</summary>
    Referral = 4
}

public enum RegistrationPaymentPlan
{
    Full = 1,
    Installments = 2,
    PayLater = 3
}

public sealed record RegistrationHistoryEntry(DateTime AtUtc, Guid? ActorUserId, string? From, string To, string Note);

public sealed record RegistrationCatalogSnapshot(
    Guid BranchId,
    Guid CourseId,
    Guid CourseLevelId,
    Guid? CourseOfferingId,
    Guid ClassGroupId,
    Guid? TeacherPersonId,
    string CourseTitle,
    string LevelTitle,
    string ClassTitle,
    Guid? PlacementTestId);

public sealed record RegistrationPriceSnapshot(
    Money BasePrice,
    Money RegistrationFee,
    Money MaterialFee,
    Money Discount,
    RegistrationDiscountKind DiscountKind,
    Guid? CouponId,
    string? CouponCode,
    string? DiscountReason,
    Guid? DiscountAuthorizedByUserId,
    RegistrationPaymentPlan Plan,
    int InstallmentCount,
    decimal? DiscountPercent = null,
    string? DiscountSource = null)
{
    public Money Subtotal => BasePrice + RegistrationFee + MaterialFee;
}
