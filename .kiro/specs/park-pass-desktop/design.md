# Design Document

## Overview

ParkPass on Windows desktop and web uses a **Liquid Glass** visual language throughout every screen. The design is inspired by translucent frosted-glass surfaces layered over a lush, cinematic park-nature background: soft greens, sun-lit foliage, sky highlights, subtle bokeh depth. Every panel is a floating pane of glass with backdrop blur, low-opacity fill, hair-thin borders, and a subtle inner light.

The system is component-driven. A small set of primitives (`GlassPane`, `GlassButton`, `GlassChip`, `GlassCard`, `GlassNav`, `GlassField`, `GlassDialog`) is composed into all screens and layouts. This keeps look-and-feel consistent whether the operator is booking a ticket, running a report, or configuring a printer from a counter PC or a browser.

The stack is Flutter (Dart 3) targeting Windows desktop and Flutter Web from the same codebase. All effects are implemented with widgets already available in Flutter (`BackdropFilter`, `ImageFilter.blur`, `ShaderMask`, `CustomPainter`) plus a small set of packages for charts, QR, printing, persistence, and platform capability detection. Windows remains the primary operations target, while web preserves the same workflows in a responsive shell.

## Design Language

### Reference

The design pulls directly from the reference image the user provided: a lush park scene with a single large glass pane occupying most of the viewport, tucked navigation pill in the top center, oversized display headline, a bright green pill CTA next to a ghost pill CTA, and two frosted feature cards at the bottom. ParkPass extends this pattern into a full operational desktop app.

### Color Tokens

All colors are technology-neutral tokens defined in `lib/core/theme/app_colors.dart`.

| Token | Value | Usage |
|---|---|---|
| `park.green.500` | `#22C55E` | Primary CTA fill ("Let's Talk" equivalent), positive KPIs, status "Valid" |
| `park.green.600` | `#16A34A` | Hover / pressed primary |
| `park.green.100` | `#DCFCE7` | Success surfaces |
| `glass.white.08` | `rgba(255,255,255,0.08)` | Default glass pane fill |
| `glass.white.14` | `rgba(255,255,255,0.14)` | Elevated glass (hover, active card) |
| `glass.white.22` | `rgba(255,255,255,0.22)` | Top nav pill, dialog surface |
| `glass.border` | `rgba(255,255,255,0.28)` | Hair-thin 1 px pane border |
| `glass.innerGlow` | `rgba(255,255,255,0.35)` | Top-edge inner highlight |
| `text.on.glass.primary` | `#FFFFFF` | Headings on glass |
| `text.on.glass.body` | `rgba(255,255,255,0.82)` | Body copy on glass |
| `text.on.glass.muted` | `rgba(255,255,255,0.60)` | Captions, meta |
| `status.warn` | `#F59E0B` | Low paper, printer warnings |
| `status.error` | `#EF4444` | Refunds, offline printer, sync errors |
| `status.info` | `#38BDF8` | Sync in progress, notifications |

Dark mode is the default and only mode; the "surface" is always the frosted glass layered over the park background, not a solid color. The scene photo itself provides the "light".

### Typography

Two families, both bundled as assets:

- **Display**: `Instrument Serif` for oversized hero headlines (Dashboard title, Login welcome). Weight 400, tracking `-1.5`. Used sparingly.
- **UI**: `Inter` for everything else. Weights 400, 500, 600. Tracking `-0.2` for headings.

Scale (px, at 1.0 device pixel ratio):

| Role | Size | Weight | Family |
|---|---|---|---|
| Display / Hero | 96 | 400 | Instrument Serif |
| H1 | 40 | 600 | Inter |
| H2 | 28 | 600 | Inter |
| H3 | 20 | 600 | Inter |
| Body Large | 16 | 400 | Inter |
| Body | 14 | 400 | Inter |
| Caption | 12 | 500 | Inter |
| Mono (ticket IDs, amounts) | 14 | 500 | `JetBrains Mono` |

### Background

The global background is a fixed-position scene composited from three layers so it feels alive without heavy CPU:

1. Base image `assets/bg/park_hero.jpg` (2560 × 1600, JPG, ~450 KB after compression).
2. A slow-moving `CustomPainter` particle layer for floating pollen / dust motes.
3. A radial vignette overlay to push focus toward the glass.

Different high-level areas use different scene variants so the app never feels monotonous:

| Route group | Scene |
|---|---|
| Auth | `park_gate.jpg` (soft dawn, low-saturation) |
| Dashboard, Reports | `park_hero.jpg` (mid-day, saturated green) |
| Rides, Booking, Tickets | `park_canopy.jpg` (tree tops, sun rays) |
| Printer, Settings, Admin | `park_dusk.jpg` (warm gold cast) |

Scenes cross-fade over 400 ms when the user navigates between groups.

### Glass Recipe

Every glass surface follows the same recipe, exposed as `GlassPane`:

```
BackdropFilter(
  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
  child: Container(
    decoration: BoxDecoration(
      color: glass.white.08,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: glass.border, width: 1),
      boxShadow: [
        BoxShadow(color: rgba(0,0,0,0.25), blurRadius: 40, offset: (0, 20)),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: topLeft, end: bottomRight,
        colors: [glass.innerGlow, transparent],
        stops: [0.0, 0.4],
      ),
    ),
  ),
)
```

Radii:

- `radius.sm` = 12 (chips, small buttons)
- `radius.md` = 20 (fields, list rows)
- `radius.lg` = 28 (cards, dialogs)
- `radius.xl` = 40 (main content panel, dashboard tiles)

Blur sigma is fixed at 24 for large panes and 12 for chips/buttons. The system pauses backdrop blur when the pane is being dragged or resized to keep frame time predictable.

### Motion

- Route transitions: 350 ms, `Curves.easeOutCubic`, cross-fade + 8 px upward slide.
- Hover on glass: 150 ms fade from `glass.white.08` to `glass.white.14`.
- Press on button: 100 ms scale to 0.97, spring back on release.
- Loading: glass-surface skeleton with a horizontally traveling highlight bar, 1.4 s loop.
- Notifications: slide in from top-right, 320 ms.

All animations respect `MediaQuery.disableAnimations` for accessibility.

### Responsive Layout

The product must feel like a true desktop control system on large screens while still working cleanly in a browser. Layout behavior is therefore breakpoint-driven:

| Breakpoint | Width | Behavior |
|---|---|---|
| `desktop.xl` | `>= 1440` | Full glass rail, persistent side panels, 3-column booking flow, dense KPI grids |
| `desktop.base` | `1280 - 1439` | Standard desktop layout with slightly tighter gutters and card widths |
| `web.compact` | `1024 - 1279` | Secondary panes collapse below primary content, KPI grids drop one column, dialogs cap at 90vw |

Rules:

- No operational screen may require horizontal scrolling at widths `>= 1024`.
- Booking, verification, dashboard, and reports keep all primary actions visible above the fold at `1280 x 800`.
- `GlassRail` becomes collapsible in `web.compact`, while `GlassNav` remains the top-level route switcher.
- Blur strength may be reduced from 24 to 18 on low-power browsers to preserve frame rate while keeping the same visual identity.

## Architecture

### Layered Structure

```
lib/
├── core/
│   ├── constants/          # route names, keys, magic numbers
│   ├── services/           # auth, printer, sync, audit, etc.
│   ├── theme/              # ThemeData, tokens, GlassTheme extension
│   ├── utils/              # money, date, business-day helpers
│   └── widgets/            # GlassPane, GlassButton, GlassField, ...
├── features/
│   ├── auth/               # login, forgot password
│   ├── dashboard/          # KPIs, charts
│   ├── rides/              # ride CRUD
│   ├── booking/            # booking flow
│   ├── tickets/            # verification, history
│   ├── printer/            # thermal printer settings + drivers
│   ├── reports/            # sales, exports
│   ├── users/              # staff, shifts, coupons, customers
│   └── settings/           # company, backup/restore, audit
├── models/                 # plain Dart data classes (Booking, Ticket, ...)
├── providers/              # state (Riverpod)
├── routes/                 # GoRouter config, guards
└── main.dart               # bootstrap: window, DB, theme, router
```

The `features/*` folders are UI-only. Business rules live in `core/services/*`. Data models are pure. State is Riverpod.

### High-Level Components

```mermaid
graph TB
    subgraph UI[UI Layer - Flutter Widgets]
        Auth[Auth Screens]
        Dash[Dashboard]
        Book[Booking Flow]
        Ver[Verification]
        Rep[Reports]
        Adm[Admin Panel]
    end

    subgraph Prov[State - Riverpod Providers]
        SessionP[SessionProvider]
        BookingP[BookingProvider]
        PrinterP[PrinterProvider]
        SyncP[SyncProvider]
    end

    subgraph Svc[Services - core/services]
        AuthSvc[AuthService]
        RideSvc[RideService]
        BookSvc[BookingService]
        PrintSvc[TicketPrintService]
        ThermSvc[ThermalPrinterService]
        VerSvc[VerificationService]
        PaySvc[PaymentService]
        RepSvc[ReportService]
        StaffSvc[StaffService]
        ShiftSvc[ShiftService]
        NotifSvc[NotificationService]
        SetSvc[SettingsService]
        AudSvc[AuditService]
        SyncSvc[SyncService]
    end

    subgraph Data[Data Layer]
        LocalDB[(SQLite / Drift)]
        Remote[(REST API)]
        Files[(File System)]
        HW[Thermal Printer]
    end

    UI --> Prov
    Prov --> Svc
    Svc --> LocalDB
    SyncSvc --> Remote
    ThermSvc --> HW
    SetSvc --> Files
    RepSvc --> Files
```

### State Management

- **Riverpod 2.5+**, code-generated providers.
- One `AsyncNotifierProvider` per feature (e.g. `bookingListProvider`, `ridesProvider`).
- Cross-cutting state (session, connectivity, current shift, active printer) uses `Notifier` singletons registered at app root.
- No `ChangeNotifier` or `Provider.of` inside widgets; use `ref.watch` / `ref.listen`.

### Data & Persistence

- Local database: **Drift** (SQLite on Windows, IndexedDB-backed storage on web). All entities in the glossary have a Drift table.
- Sync: `SyncService` reads a `sync_queue` table populated by triggers on each write.
- Files on Windows: `path_provider` for the `AppData\ParkPass` folder; backups and report exports live there by default.
- Files on web: exports use browser download flows and restore uses user-selected uploads.

### Platform Capability Matrix

| Capability | Windows Desktop | Web |
|---|---|---|
| Full module navigation | Yes | Yes |
| Offline local persistence | Yes | Yes |
| QR scanning / camera verification | Yes | Yes, subject to browser camera permission |
| USB thermal printer | Yes | No |
| Bluetooth thermal printer | Yes | No |
| LAN thermal printer | Yes | Yes, where browser/network policy allows |
| Browser print / PDF fallback | Yes | Yes |
| Native window sizing via `window_manager` | Yes | No |

## Components and Interfaces

### Core Widgets (`lib/core/widgets`)

#### `GlassPane`

Base primitive. Everything glass extends this.

```
GlassPane({
  Widget child,
  double radius = 28,
  double blur = 24,
  double fillOpacity = 0.08,
  EdgeInsets padding,
  Border? border,
  List<BoxShadow>? shadows,
  bool innerGlow = true,
  VoidCallback? onTap,
});
```

#### `GlassNav`

Top-center navigation pill matching the reference. Holds up to 6 entries; overflow collapses into a `⋯` menu. Selected entry shows a small filled pill behind the label.

Right side hosts a `GlassButton.ghost` labeled "Contact" in the mock; in ParkPass it hosts the operator avatar and shift indicator.

#### `GlassButton`

Three variants:

- `.primary` — solid `park.green.500` fill, white label, medium radius, subtle green glow.
- `.ghost` — glass surface, white label, hair border.
- `.icon` — 40×40 square glass with centered icon.

All variants animate scale + fill on hover / press.

#### `GlassField`

Single-line and multi-line text input on a glass surface. Floating label lifts on focus. Errors show a red hairline under the field with a small text hint.

#### `GlassCard`

Container variant of `GlassPane` with a `header` slot (title + trailing icon), `body`, and optional `footer`. Used everywhere KPIs, forms, and lists live.

#### `GlassDialog`

Full-screen dim + centered `GlassPane` at `radius.lg`. Traps focus and supports Esc to close.

#### `GlassChip`

Small pill for status ("Valid", "Used", "Expired", "Cancelled"), for filter tags, and for ride tags (age restriction, height restriction).

#### `GlassScaffold`

Route-level scaffold that composes:

1. Fixed `BackgroundScene` (the park photo + particles).
2. Top-center `GlassNav`.
3. Left-mounted `GlassRail` for feature navigation.
4. Content slot.
5. Bottom `GlassStatusBar` (connectivity, printer status, active shift).

Every route in the app uses `GlassScaffold`.

### Feature Screens

Each screen is a composition of the primitives above. Below is the design intent for each of the 21 requirements — no widget code, just structure.

#### 1. Login (Req 1)

- Centered `GlassPane` at 480 × 560, radius 40.
- Instrument Serif "Welcome back." headline.
- Two `GlassField` (username, password), one `GlassButton.primary` "Sign in", one `GlassButton.ghost` "Forgot password".
- Failed attempts show a small red inline message; account-locked state swaps the CTA for a countdown chip.
- Background scene: `park_gate.jpg`.

#### 2. Forgot Password

- Same shell as Login. Single email field. On submit, screen dissolves to a `GlassCard` confirmation with "Check your inbox" and a "Back to sign in" ghost button.

#### 3. Dashboard (Req 3)

- Hero row: Instrument Serif "Good morning, {name}." + Inter subtitle with today's business day.
- KPI grid: 4 tiles top row (`Today's Sales`, `Tickets Sold`, `Visitors Today`, `Active Bookings`). 3 tiles second row (`Cash Collection`, `Refunds`, `Peak Hours`). Each tile is a `GlassCard` with the KPI value in H1 white and a tiny sparkline underneath.
- Charts row: Two large `GlassCard`s side by side — `Daily Sales` line chart (30 days) and `Monthly Revenue` bars (12 months). Third full-width `GlassCard` for `Ride Popularity` horizontal bars.
- Right column: `Recent Transactions` list, 10 rows, monospace amounts, status chips.
- Ticket Operator role sees a stripped view: just Tickets Sold, Active Bookings, Recent Transactions.

#### 4. Ride Management (Req 4)

- Left `GlassRail` selected on "Rides".
- Top: search `GlassField` + "Add Ride" primary button.
- Grid of ride cards (`GlassCard`, 320 × 260 each). Card header shows ride image bleeding into the top of the glass with a gradient scrim; body shows name, price, capacity, status chip; footer shows edit / delete icon buttons.
- Add/Edit opens `GlassDialog` with fields: name, capacity, price, duration, status dropdown, age/height restrictions, image picker.

#### 5. Ticket Booking (Req 5)

- Three-column flow inside one big `GlassPane`:
  1. **Select Ride** — grid of ride tiles like Ride Management, but smaller and selectable.
  2. **Compose Tickets** — for each Ticket_Type (Adult, Child, VIP) a `GlassCard` row with `-` `count` `+` stepper. Date picker and time-slot grid (glass chips) below.
  3. **Summary** — subtotal, tax, discount, coupon field (`GlassField` with an "Apply" chip), final amount in H1. Two primary CTAs: "Take Payment" and ghost "Save Draft".
- Validation errors surface as red hairlines under the offending row.

#### 6. Multi-Ticket Printing (Req 6)

- After payment, a full-screen `GlassDialog` opens showing a vertical stack of ticket previews (miniaturized ticket receipts) with a progress bar `Printing 3 of 10…`.
- Each successful ticket flips its preview to a green check; each failure shows a red bar and a `Reprint` chip.
- Bottom sticky bar: `Reprint failed`, `Print all again`, `Done`.

#### 7. Thermal Printer Settings (Req 7)

- Left `GlassRail` on "Printer".
- Top segmented control: `USB` `LAN` `Bluetooth`.
- List of discovered printers as `GlassCard` rows with radio selection.
- Right sidebar `GlassCard` for settings: paper width (58 / 80 pill toggle), Auto Cut switch, Logo switch, Footer Message text area, Test Print primary button.

#### 8. Ticket Verification (Req 8)

- Split screen: left is a big `GlassPane` with the operator's webcam feed (or a "waiting for scan" state) and a QR crosshair overlay.
- Right is result panel — huge status word ("VALID", "USED", "EXPIRED", etc.) in Instrument Serif, colored by status token, over a details block: Ticket ID (mono), Ride, Date, Visitor #.
- Secondary input at the bottom: `GlassField` "Enter Ticket Number" + "Verify" ghost button.
- On a Valid result, the `Admit` primary button lights up with a soft green glow and, once tapped, plays a 200 ms confetti-like particle burst above the result.

#### 9. Booking History (Req 9)

- Top: filter row of `GlassChip`s (Ticket #, Customer, Ride, Date). Each opens a small `GlassDialog` for input.
- Below: table inside a `GlassPane`. Sticky header, hoverable rows, monospace for amounts and IDs. Row hover reveals action icons on the right: `View`, `Reprint`, `Refund`, `Cancel`.
- View opens a `GlassDialog` with the booking header, ticket list, payments, and audit trail.

#### 10. Sales Management (Req 10)

- Tab bar (glass pill): `Daily` `Monthly` `Ride` `Cashier` `Payment` `Discount`.
- Each tab renders a `GlassCard` with the appropriate table + a small chart. Empty states show a soft empty illustration and a "No data for the selected period" line.

#### 11. Payment (Req 11)

- Reached from Booking Summary. `GlassDialog` at radius.lg.
- Method chips at top: `Cash` `Card` `JazzCash` `EasyPaisa` `Bank Transfer`. Selecting a chip opens the appropriate input area.
- "Split Payment" toggle adds up to 5 method rows; a running sum vs. Final Amount is shown in mono, turning green when they match, red when not.
- Primary CTA "Charge {amount}".

#### 12. Customers (Req 12, Optional)

- Only visible if enabled in Settings.
- List view identical shape to Booking History.
- Customer detail is a `GlassPane` with header (name, phone, email, membership chip), a loyalty-points ring gauge, and a visit-history list.

#### 13. Coupons (Req 13)

- Grid of coupon cards (`GlassCard`). Each shows code (mono, uppercase, H2), discount type + value badge, expiry countdown, usage bar (used / limit).
- Expired coupons desaturate to 40% opacity; usage-exhausted coupons show a diagonal cross-hatch.

#### 14. Reports (Req 14)

- Left `GlassRail` on "Reports".
- Report picker column with `GlassCard` rows: Daily, Monthly, Yearly, Ride Revenue, Cash, Ticket, Operator, Refund.
- Selected report renders on the right with a header (title, filters, date range picker) and a table + optional chart.
- Bottom-right floating `GlassButton.primary` "Export" opens a menu with PDF and Excel options.

#### 15. Staff Management (Req 15)

- List of staff on left column (`GlassCard` rows with avatar, name, role chip). "Add Staff" primary button at top.
- Right column: detail / edit form when a row is selected. Fields for username, full name, role dropdown, deactivate switch. Actions record to audit log.

#### 16. Shift Management (Req 16)

- Full-screen `GlassDialog` on shift start / end.
- Start: big Instrument Serif "Start of Shift", operator name, opening cash `GlassField`, primary "Open Register".
- End: three tiles — Opening Cash, Cash Sales, Cash Refunds — computed live from the shift. Closing Cash field. Cash Difference tile updates as the operator types, colored green when zero, red when non-zero. Primary "Close Register" (disabled until closing cash entered).

#### 17. Notifications (Req 17)

- A `GlassPane` slide-out on the right, 360 px wide.
- Grouped by category: Printer, Rides, System.
- Each notification row is a `GlassCard` with icon, title, timestamp, "Dismiss" ghost button. Unread notifications carry a green dot.

#### 18. Settings (Req 18)

- Left `GlassRail` on "Settings".
- Vertical sections: Company (logo picker, name, footer), Tax & Currency, Language, Backup & Restore.
- Backup / Restore section has two big primary buttons; a "Last backup: X" caption sits underneath.

#### 19. Audit Logs (Req 19)

- Super Admin only. `RBAC_Service` denies others at the route guard.
- Full-width `GlassPane` table with columns Timestamp (mono), Actor, Action, Target Entity, Target ID, Outcome, Details.
- Top filter bar: actor picker, action multi-select, entity multi-select, date range picker, free-text search.

#### 20. Sync / Offline (Req 20)

- Not a screen; it's the bottom `GlassStatusBar` and a slide-in banner.
- Status bar shows: connectivity dot (green / grey), pending sync count, printer state, active shift name.
- On sync failure or conflict, a red hairline banner drops from under the status bar with an "Open Sync Center" ghost button that leads to a `GlassDialog` listing failed / conflict records with actions per record.

#### 21. Admin Panel (Req 21)

- The `GlassRail` for Super Admin lists all management views: Users, Rides, Bookings, Sales, Reports, Printers, Settings, Audit, Sync.
- Panel is essentially a router hub; each menu simply routes to the existing feature screen with an admin filter applied (e.g. Bookings view shows all cashiers' bookings, not just the current user's).

## Data Models

Data classes are pure Dart, generated from Drift tables. Only the shape is relevant to design; storage details live in the implementation.

```
class Ride {
  int id;
  String name;
  int capacity;
  double ticketPrice;
  int durationMinutes;
  RideStatus status;         // Open, Closed, Maintenance
  int ageRestriction;
  int heightRestrictionCm;
  String? imagePath;
  DateTime? deletedAt;       // soft delete
}

class Booking {
  int id;
  int rideId;
  DateTime date;
  String timeSlot;           // "10:00-10:30"
  int customerId?;
  double subtotal;
  double tax;
  double discount;
  double finalAmount;
  String? couponCode;
  int operatorId;
  DateTime createdAt;
  BookingStatus status;      // Confirmed, Refunded, Cancelled
}

class Ticket {
  String id;                 // UUID v4, printed as "PP-XXXX-XXXX"
  int bookingId;
  int rideId;
  DateTime date;
  String timeSlot;
  TicketType type;           // Adult, Child, VIP
  double unitPrice;
  int ticketNumber;          // sequential in business day
  int visitorNumber;         // sequential in booking, starts at 1
  TicketStatus status;       // Valid, Used, Expired, Cancelled
  String qrPayload;          // encodes ticket id
  DateTime createdAt;
  DateTime? usedAt;
  bool printed;
}

class Payment {
  int id;
  int bookingId;
  double amount;
  PaymentMethod method;      // Cash, Card, JazzCash, EasyPaisa, BankTransfer
  DateTime timestamp;
  int operatorId;
  bool voided;
}

class Refund {
  int id;
  int paymentId;
  double amount;
  int operatorId;
  DateTime timestamp;
  String reason;
}

class User {
  int id;
  String username;
  String fullName;
  UserRole role;             // SuperAdmin, Manager, Cashier, TicketOperator
  String passwordHash;
  String? email;
  bool active;
  DateTime createdAt;
}

class Shift {
  int id;
  int operatorId;
  DateTime startedAt;
  DateTime? endedAt;
  double openingCash;
  double? closingCash;
  double cashSales;
  double cashRefunds;
  double? cashDifference;
  ShiftStatus status;        // Open, Closed
}

class Coupon {
  int id;
  String code;               // uppercase, unique case-insensitive
  DiscountType type;         // Percent, Fixed
  double value;
  DateTime expiryDate;
  int usageLimit;
  int usageCount;
}

class Customer {
  int id;
  String name;
  String phone;
  String email;
  MembershipTier tier;       // None, Standard, Premium
  int loyaltyPoints;
  DateTime createdAt;
}

class AuditEntry {
  int id;
  int actorId;
  String actionType;         // "ticket.print", "ride.update", ...
  String targetEntityType;
  String targetEntityId;
  Map<String, dynamic> details;  // JSON, field-level changes
  String outcome;            // "success", "failure"
  DateTime timestamp;        // UTC
}

class SyncEnvelope {
  int localId;
  String entityType;
  String payload;            // JSON snapshot
  DateTime createdAt;
  SyncStatus status;         // Pending, Synchronized, SyncFailed, PushFailed, ConflictPending
  String? error;
}
```

## Business Flows

### Booking to Print

```mermaid
sequenceDiagram
    participant U as Operator
    participant B as BookingScreen
    participant BS as BookingService
    participant P as PaymentService
    participant PS as TicketPrintService
    participant TS as ThermalPrinterService
    participant AS as AuditService
    participant DB as Local DB

    U->>B: Select ride, quantities, slot
    B->>BS: computeTotals()
    BS-->>B: subtotal, tax, final
    U->>B: Take Payment
    B->>P: charge(finalAmount, method)
    P->>DB: persist Payment
    P-->>B: paymentId
    B->>BS: confirm(bookingDraft)
    BS->>DB: persist Booking + N Tickets (atomic)
    BS->>PS: printBatch(tickets)
    loop for each Ticket
        PS->>TS: sendJob(ticket)
        alt success within 30s
            TS-->>PS: ok
            PS->>DB: mark printed
            PS->>AS: audit(print, ticketId)
        else failure or timeout
            PS->>DB: mark unprinted, keep Valid
            PS->>AS: audit(print_failed, ticketId)
        end
    end
    PS-->>B: batch result (successes, failures)
```

### Verification

```mermaid
sequenceDiagram
    participant U as Ride Operator
    participant V as VerificationScreen
    participant VS as VerificationService
    participant AS as AuditService
    participant DB as Local DB

    U->>V: Scan QR
    V->>VS: verify(qrPayload, rideId, businessDay)
    VS->>DB: fetch Ticket by id
    alt ticket not found
        VS-->>V: NotFound
    else status != Valid
        VS-->>V: AlreadyUsed / Cancelled / Expired
    else date < today
        VS-->>V: Expired
    else date > today
        VS-->>V: NotYetValid
    else assignedRide != rideId
        VS-->>V: WrongRide
    else all good
        VS->>DB: set status=Used, usedAt=now
        VS->>AS: audit(verify_ok, ticketId, rideId)
        VS-->>V: Admit
    end
```

### Offline & Sync

```mermaid
sequenceDiagram
    participant App
    participant Svc as Any service (Booking, Payment...)
    participant Q as sync_queue
    participant Sync as SyncService
    participant API as Remote API

    Svc->>Q: enqueue(entity)
    Note over App,Sync: When offline, records stay in queue
    Sync->>App: connectivity restored
    Sync->>Q: fetch pending ordered by createdAt
    loop for each envelope
        Sync->>API: PUT /sync/{entity}
        alt 2xx
            Sync->>Q: mark synchronized
        else 4xx validation
            Sync->>Q: mark sync_failed with error
            Sync->>NotifSvc: notify SuperAdmin
        else conflict (id exists differently)
            Sync->>Q: mark conflict_pending
            Sync->>NotifSvc: notify SuperAdmin
        else 5xx or network drop
            Sync->>Q: mark push_failed batch
            Sync-->>App: stop, wait for manual retry
        end
    end
```

## Error Handling

- Every service method returns `Result<T, ServiceError>` where `ServiceError` is a sealed class: `ValidationError`, `AuthorizationError`, `NotFoundError`, `ConflictError`, `ExternalError`, `TimeoutError`.
- Widgets render errors as either an inline hairline (form fields) or a `GlassCard` banner (screen-level).
- Fatal errors are captured by a global `Zone` handler that shows a `GlassDialog` and records to a crash log at `AppData\ParkPass\crash\*.log`.
- Verification fails safe: any error path rejects admission.
- Print failures are per-ticket, never per-batch — the batch always completes so the operator sees the full picture.

## Security

- Passwords: `PBKDF2-HMAC-SHA256`, 210 000 iterations, 16-byte random salt. Hash and salt stored in `users` table.
- Session: in-memory only; on process exit or 30-minute inactivity, session drops.
- Role checks are enforced twice: at the route guard in `GoRouter` and inside each `Service` method. Widgets are not the source of truth.
- Audit entries are append-only via a DB trigger that raises on UPDATE / DELETE against the `audit` table.
- Backup files are written with the same permissions as the app's AppData folder; content is not encrypted by default — an "encrypt backup" checkbox in Settings can enable AES-GCM with a user-provided passphrase.
- Offline data at rest is not encrypted; this is documented as an operational risk in the Settings screen.

## Performance

Targets on a mid-range Windows laptop (i5-1235U, integrated GPU, 16 GB RAM):

| Interaction | Target |
|---|---|
| Cold app start to Login | ≤ 2.0 s |
| Login → Dashboard render | ≤ 1.2 s |
| Route change | ≤ 350 ms |
| Booking confirm → first ticket printed | ≤ 3.0 s |
| Verification result on scan | ≤ 2.0 s (Req 8) |
| Dashboard KPI refresh | ≤ 10 s (Req 3.5) |

Techniques:

- Backdrop blur is expensive; it's paused during resize / drag using a `NotificationListener<ScrollNotification>` + `WindowListener`.
- Large lists (Booking History, Audit Log) use `ListView.builder` with sticky headers, never `SingleChildScrollView`.
- Charts use `fl_chart`; datasets over 500 points are pre-aggregated by the service before reaching the widget.
- Route transitions cross-fade the background scene but keep the previous route's snapshot to avoid re-blurring during the transition.

## Dependencies

To be added to `pubspec.yaml`:

| Package | Purpose |
|---|---|
| `flutter_riverpod` ^2.5.1 | State management |
| `riverpod_annotation` ^2.5.1 | Codegen for providers |
| `go_router` ^14.0.0 | Routing, guards |
| `drift` ^2.18.0 | Local SQLite ORM |
| `drift_flutter` ^0.2.0 | Drift Windows glue |
| `path_provider` ^2.1.3 | AppData folder |
| `fl_chart` ^0.68.0 | Line, bar, pie charts |
| `qr_flutter` ^4.1.0 | QR code generation on tickets |
| `mobile_scanner` ^5.0.0 | QR scanning at verification |
| `esc_pos_utils_plus` ^2.0.0 | ESC/POS command generation |
| `esc_pos_printer_plus` ^1.0.0 | USB / LAN printer transport |
| `flutter_blue_plus` ^1.32.0 | Bluetooth printer transport |
| `printing` ^5.13.0 | PDF export for reports |
| `excel` ^4.0.0 | Excel export for reports |
| `crypto` ^3.0.3 | PBKDF2 password hashing |
| `intl` ^0.19.0 | Currency, date, locale formatting |
| `window_manager` ^0.4.0 | Windows-native window control |
| `connectivity_plus` ^6.0.3 | Online/offline detection across desktop and web |
| `google_fonts` ^6.2.1 | Inter & Instrument Serif (or bundled) |
| `flutter_animate` ^4.5.0 | Motion presets |

Assets:

- `assets/bg/park_gate.jpg`
- `assets/bg/park_hero.jpg`
- `assets/bg/park_canopy.jpg`
- `assets/bg/park_dusk.jpg`
- `assets/logo/parkpass.svg`
- `assets/icons/*.svg` (custom line icons for glass buttons)

## Correctness Properties

The design enforces the following invariants across services. Each is testable and each maps back to at least one requirement.

### Property 1: Ticket uniqueness

`Ticket.id` is globally unique. A UNIQUE index on `tickets.id` and a UNIQUE index on `tickets.qr_payload` guarantees this at the storage layer.

**Validates: Requirements 6.1**

### Property 2: Booking atomicity

A `BookingService.confirm` call either persists the Booking, all N Tickets, the Payment, and the audit entries in a single transaction, or persists none.

**Validates: Requirements 5.8, 6.1**

### Property 3: Capacity conservation

For every Ride and time slot, `sum(tickets active in slot) ≤ ride.capacity` at all times. Enforced by a transactional capacity decrement in `BookingService.confirm` and a matching increment in `BookingService.cancel`.

**Validates: Requirements 4.9, 5.5, 9.9**

### Property 4: Money conservation per shift

For every closed Shift, `closingCash = openingCash + cashSales - cashRefunds + cashDifference`. `cashDifference` is stored, never re-derived.

**Validates: Requirements 16.3**

### Property 5: Split payment sum

For every confirmed Booking with a split Payment, `sum(payment.amount) == booking.finalAmount` at 2-decimal precision.

**Validates: Requirements 11.3, 11.4**

### Property 6: Coupon usage bound

`Coupon.usageCount ≤ Coupon.usageLimit` at all times. Enforced by a conditional UPDATE in `CouponService.increment`.

**Validates: Requirements 13.6, 13.9**

### Property 7: Audit append-only

Rows in the `audit` table cannot be updated or deleted. Enforced by a DB trigger that raises on UPDATE / DELETE.

**Validates: Requirements 19.5**

### Property 8: RBAC monotonicity

A user cannot grant a permission they do not themselves possess. Enforced in `StaffService.assignRole` before any write.

**Validates: Requirements 2.10, 15.4**

### Property 9: Verification fail-safe

Any exception in `VerificationService.verify` results in an `Admission Denied` outcome; no path can return `Admit` on error.

**Validates: Requirements 8.11**

### Property 10: Sync ordering

When online, `SyncService` pushes envelopes strictly in `createdAt` ascending order and does not skip on partial failure.

**Validates: Requirements 20.3, 20.5**

### Property 11: No plaintext passwords

`users.password_hash` never stores plaintext; `AuthService.hash` uses PBKDF2 with the configured iteration count and salt.

**Validates: Requirements 1.10**

## Testing Strategy

- **Widget tests** for each core widget (`GlassPane`, `GlassButton`, `GlassField`, ...): golden tests against reference frames of the reference image aesthetic.
- **Unit tests** per service: `BookingService.computeTotals`, `VerificationService.verify`, `CouponService.apply`, `ShiftService.close`.
- **Integration tests** for the two critical flows: full booking → print sequence, and offline → sync sequence, using a mock `ThermalPrinterService` and a fake remote.
- **RBAC tests**: for every route, a table-driven test asserts allowed/denied for each of the four roles.
- **Manual visual QA** on Windows 11 at 100%, 125%, 150% DPI scaling and on Chrome / Edge at 1024, 1280, 1440, and 1920 widths to confirm blur, borders, responsive behavior, and font rendering.
