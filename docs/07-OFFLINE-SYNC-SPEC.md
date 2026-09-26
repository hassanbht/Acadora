# 07 — Offline Sync Spec (اپ مدرس)

## چرا Command Queue و نه State Sync

State sync دوطرفه (LWW روی هر فیلد) در داده مالی فاجعه می‌سازد. مدل درست:

```
دستگاه، «قصد» را ذخیره می‌کند (Command)، نه «حالت» را.
سرور تنها منبع حقیقت است.
```

## Drift Schema (محلی)

```dart
class LocalSessions   // کش جلسات ۷ روز آینده و ۳۰ روز گذشته
class LocalStudents   // زبان‌آموزان کلاس‌های همین مدرس
class LocalAttendance // draft attendance، با syncStatus
class OutboxCommands  // صف دستورات
class SyncMeta        // lastServerCursor, lastSyncAt
```

```dart
enum SyncStatus { local, queued, sending, synced, conflict, failed }
```

## Outbox Command

```json
{
  "commandId": "uuid-v7",          // Idempotency key
  "type": "attendance.finalize",
  "sessionId": "...",
  "payload": { "records": [{"studentId":"...","status":"Late","minutesLate":12}] },
  "clientCreatedAt": "2026-08-25T14:32:11Z",
  "deviceId": "...",
  "baseVersion": 4,                 // نسخه‌ای که کاربر دیده بود
  "attempts": 0
}
```

## پروتکل Sync

```
POST /api/v1/sync/commands   { commands: [...] }      → { results: [{commandId, status, serverState?}] }
GET  /api/v1/sync/pull?cursor=...&since=...           → { changes: [...], nextCursor }
```
- Push اول، Pull بعد.
- `status`: `applied | duplicate | rejected | conflict`
- Backoff نمایی: 2s, 8s, 30s, 2m, 10m (سقف). حداکثر ۷۲ ساعت نگهداری، بعد نمایش خطا به کاربر.

## قواعد حل تعارض

| موقعیت | قاعده |
|---|---|
| Command تکراری (همان commandId) | `duplicate` — بی‌خطر |
| مدرس آفلاین Finalize کرد، منشی هم آنلاین Finalize کرد | **اولین Finalize برنده است**؛ دومی → `conflict` و به مدرس نمایش «این جلسه قبلاً توسط X ثبت شده — مشاهده/اصلاح؟» |
| جلسه در سرور Cancel شده | `rejected` با دلیل؛ اپ داده محلی را پاک و پیام نشان می‌دهد |
| `baseVersion` قدیمی ولی بدون تداخل فیلدی | اعمال + هشدار |

**هرگز Silent Merge روی داده مالی.** اگر تعارض بود، به انسان نشان بده.

### پیاده‌سازی سرور (Phase 2) و تصمیم دامنه‌ای باز
- دستورات `MarkAttendance` / `attendance.mark` / `attendance.record` و `ConfirmSessionJournal` / `attendance.confirm` واقعاً اعمال می‌شوند (`OfflineAttendanceCommandHandler`) با همان قواعد REST: دامنه جلسه (مدرس از توکن)، لغو ← `rejected`، نهایی‌شده ← `conflict` + وضعیت سرور، هر هنرجو ثبت‌نام معتبر برای همان جلسه. `attendance.finalize` پس از بررسی ← `rejected` (`sync.finalize_online_only`) چون کسر لجر فقط از finalize آنلاین است. نوع ناشناخته ← `rejected`.
- `commandId` باید GUID باشد؛ تکرار در همان batch یک‌بار پردازش می‌شود؛ شناسه‌ای که کاربر/tenant دیگری استفاده کرده ← `rejected`؛ ثبت حضور و `sync_command_log` اتمی‌اند.
- **تصمیم دامنه‌ای باز (نیاز به تأیید محصول):** «مدرس آفلاین *حاضر* ثبت کرده، منشی/مدیر آنلاین همان هنرجو را *غایب* ثبت کرده، جلسه هنوز نهایی نشده، مدرس وصل می‌شود.» اسپک این حالت را تعریف نکرده است. پیاده‌سازی فعلی طبق قاعده «هرگز Silent Merge؛ اگر شک داری به انسان نشان بده»: اگر رکورد سرور توسط **کاربر دیگری** با **وضعیتی متفاوت** ثبت شده باشد، کل دستور `conflict` با وضعیت سرور برمی‌گردد و چیزی نوشته نمی‌شود (همان کاربر ← اعمال). گزینه‌های جایگزین (مثلاً «آخرین نوشتن برنده» یا «منشی همیشه برنده») باید توسط مالک محصول انتخاب شوند.

## چک‌لیست تست آفلاین (باید در CI باشد)

- [ ] هواپیما مود کامل، ثبت ۳ کلاس، بازگشت شبکه → همه sync
- [ ] Kill کردن اپ وسط ارسال → بدون رکورد تکراری
- [ ] تغییر ساعت دستگاه (۲ روز جلوتر) → سرور clientCreatedAt را نمی‌پذیرد، از serverTime استفاده می‌کند
- [ ] توکن منقضی حین Sync → Refresh و ادامه صف، بدون از دست رفتن دستور
- [ ] ۵۰۰ دستور در صف → UI هنگ نکند
