---
name: academy-iran-locale
description: Iran-market requirements for Academy OS — Jalali calendar handling, Persian text normalization and search, RTL layout, Persian/English localization parity, SMS pattern rules, payment gateway adapters, and Iranian identity/phone validation. Use this skill whenever writing date logic, search logic, localization files, report formatting, SMS or payment integration code, or any user-facing string in this repo. Load it before formatting any date or building any search query over person names.
---

# Academy OS — Iran / Persian Locale

Background: `docs/08-IRAN-CONTEXT.md`.

## Dates

- Store `timestamptz` UTC. Display Jalali in `Asia/Tehran`. One conversion point per platform:
  - C#: `SharedKernel/JalaliDate.cs` (wraps `PersianCalendar`)
  - Dart: `core/jalali/jalali_formatter.dart` (wraps `shamsi_date`)
- **Week starts Saturday.** Weekend = Friday (some tenants also Thursday afternoon — make it a setting).
- Monthly reports are Jalali months. "گزارش فروردین" must not be "21 Mar – 20 Apr".
- Exclude official holidays and Nowruz (2–3 weeks) from session generation; extend package expiry accordingly.
- Test leap years explicitly (1403 is a leap year; 1404 is not).

## Persian text

Normalize on write **and** before search:
```
ي → ی · ك → ک · ة → ه · ؤ/إ/أ → و/ا/ا
Arabic-Indic & Persian digits → Latin
ZWNJ (U+200C) → space  ·  collapse whitespace  ·  trim
```
Store the result in `person.search_name` and query that column (trigram index).
Without this, receptionists cannot find "محمّدرضا" by typing "محمدرضا" and the product feels broken on day one.

## Numbers & currency

- Store Rial. Display Toman by default (`amount / 10`) with the unit visible — never guess the unit in a UI string.
- Persian digits for display, Latin digits inside input fields, IBANs, invoice numbers and anything copyable.
- Group with `،`-free standard thousands separator; use `intl` / `NumberFormat` with the `fa` locale.

## Identity & phone

- Phone is the identity anchor. Store E.164 (`+98912…`), accept `0912…` and `98912…` on input.
- National ID: validate the checksum, but **never make it required** (foreign nationals, young children).

## SMS

- Bulk SMS requires a registered pattern/template code — keep `sms_pattern_code` on `notification_template`.
- Push first, SMS only for critical events or when the user has no app. Track cost per message and per tenant wallet.
- Respect quiet hours (default 22:00–08:00) except for genuinely urgent messages.

## Payments

Use `IPaymentGateway`. Support `Cash` and `CardToCard` (receipt upload + receptionist approval) as first-class methods — a large share of real payments arrive this way. Always verify server-side and settle idempotently; never trust the callback payload alone.

## Localization files

`fa` is the source of truth. `en` must have full key parity (CI check). No hardcoded user-facing strings anywhere, including error messages and PDF templates.
