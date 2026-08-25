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

## چک‌لیست تست آفلاین (باید در CI باشد)

- [ ] هواپیما مود کامل، ثبت ۳ کلاس، بازگشت شبکه → همه sync
- [ ] Kill کردن اپ وسط ارسال → بدون رکورد تکراری
- [ ] تغییر ساعت دستگاه (۲ روز جلوتر) → سرور clientCreatedAt را نمی‌پذیرد، از serverTime استفاده می‌کند
- [ ] توکن منقضی حین Sync → Refresh و ادامه صف، بدون از دست رفتن دستور
- [ ] ۵۰۰ دستور در صف → UI هنگ نکند
