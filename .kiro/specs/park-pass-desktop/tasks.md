# Implementation Plan: ParkPass Desktop + Web

## Overview

Convert the ParkPass design into a series of prompts for a code-generation LLM that will implement each step with incremental progress. Each prompt builds on the previous ones and ends with wiring things together. Implementation is in Dart / Flutter for Windows desktop and Flutter Web using Riverpod, Drift, GoRouter, and the packages listed in the design.

Testing follows the design's Correctness Properties section: each property becomes its own property-based test sub-task (using `package:test` + `package:glados` for shrinking generators, or `package:test` with hand-rolled random cases where Glados does not fit). Property test sub-tasks are marked optional (`*`) so an MVP path can skip them, but they should be run before shipping.

## Tasks

- [ ] 1. Set up desktop + web project shell, folder structure, and dependencies
  - Enable Windows desktop and web targets in the existing Flutter project and configure `window_manager` for a 1440x900 default desktop window with a minimum size of 1200x760.
  - Add all packages from the design's Dependencies table to `pubspec.yaml` with pinned versions.
  - Create the `lib/core/{constants,services,theme,utils,widgets}` and `lib/features/{auth,dashboard,rides,booking,tickets,printer,reports,users,settings}` folders with placeholder barrel files.
  - Register `assets/bg/*.jpg`, `assets/logo/*.svg`, `assets/icons/*.svg`, and font files (`Inter`, `Instrument Serif`, `JetBrains Mono`) in `pubspec.yaml`.
  - Wire `main.dart` to boot `WindowManager` only on desktop, initialize web-safe app startup, load config, and mount a placeholder `MaterialApp` using a `ProviderScope`.
  - _Requirements: 18.1, 22.1_

- [ ] 2. Build the Liquid Glass design system
  - [ ] 2.1 Implement color, radius, spacing, and typography tokens
    - Create `lib/core/theme/app_colors.dart`, `app_radii.dart`, `app_spacing.dart`, `app_typography.dart` with the exact tokens from the design's Color Tokens and Typography tables.
    - Add a `GlassTheme` ThemeExtension and register it on `ThemeData` in `lib/core/theme/app_theme.dart`.
    - _Requirements: 18.1, 18.8_

  - [ ] 2.2 Implement `GlassPane`, `GlassCard`, `GlassChip`, and `GlassButton`
    - Follow the Glass Recipe exactly (`BackdropFilter` blur 24 large / 12 small, fill opacity 0.08, hair border 0.28, inner-glow gradient).
    - `GlassButton` has `.primary`, `.ghost`, and `.icon` variants with the hover/press motion described.
    - Pause `BackdropFilter` during desktop window drag/resize via a `WindowListener`, and reduce blur strength on compact web layouts when frame time degrades.
    - _Requirements: 3.1, 3.5, 22.4_

  - [ ] 2.3 Implement `GlassField`, `GlassDialog`, `GlassNav`, `GlassRail`, and `GlassStatusBar`
    - `GlassField` supports single and multi-line, floating label, and red hairline error state.
    - `GlassDialog` traps focus, closes on Esc, dims background.
    - `GlassNav` (top-center pill) and `GlassRail` (left) provide the primary navigation surfaces.
    - `GlassStatusBar` renders connectivity dot, pending sync count, printer state, and active shift name (stub sources for now).
    - _Requirements: 20.8, 17.1, 17.2_

  - [ ] 2.4 Implement `BackgroundScene` and `GlassScaffold`
    - `BackgroundScene` composites the base park photo + slow particle `CustomPainter` + radial vignette, and cross-fades scenes over 400 ms when the route group changes.
    - `GlassScaffold` composes `BackgroundScene`, `GlassNav`, `GlassRail`, content slot, `GlassStatusBar`, and responsive breakpoints for desktop and compact web layouts.
    - Respect `MediaQuery.disableAnimations` for accessibility.
    - _Requirements: 3.1, 22.2, 22.3, 22.4_

  - [ ]* 2.5 Widget golden tests for glass primitives
    - Golden test each of `GlassPane`, `GlassButton` variants, `GlassField` states, `GlassCard`, `GlassChip` states, `GlassDialog`, `GlassNav`, `GlassScaffold` against reference frames.
    - _Requirements: 3.1_

- [ ] 3. Set up the data layer with Drift
  - [ ] 3.1 Define Drift tables for every entity in the Data Models section
    - Create `lib/core/data/database.dart` with tables: `Rides`, `Bookings`, `Tickets`, `Payments`, `Refunds`, `Users`, `Shifts`, `Coupons`, `Customers`, `AuditEntries`, `SyncEnvelopes`, `Notifications`, `AppSettings`.
    - UNIQUE index on `tickets.id` and UNIQUE index on `tickets.qr_payload` (Property 1 storage).
    - Add a DB trigger that raises on UPDATE or DELETE against the `audit_entries` table (Property 7 storage).
    - Configure storage to use `AppData\ParkPass\parkpass.sqlite` on Windows and IndexedDB-backed Drift storage on web.
    - _Requirements: 6.1, 19.5, 20.1, 22.1_

  - [ ] 3.2 Implement pure Dart model classes and mappers
    - Create `lib/models/*.dart` matching the design's Data Models section (`Ride`, `Booking`, `Ticket`, `Payment`, `Refund`, `User`, `Shift`, `Coupon`, `Customer`, `AuditEntry`, `SyncEnvelope`) and mappers to/from the Drift row types.
    - Include enums: `RideStatus`, `BookingStatus`, `TicketStatus`, `TicketType`, `PaymentMethod`, `UserRole`, `ShiftStatus`, `DiscountType`, `MembershipTier`, `SyncStatus`.
    - _Requirements: 4.2, 5.9, 6.3, 11.1, 12.2, 13.1, 16.1_

  - [ ] 3.3 Implement `Result<T, ServiceError>` and the sealed error hierarchy
    - Create `lib/core/services/result.dart` and `service_error.dart` (`ValidationError`, `AuthorizationError`, `NotFoundError`, `ConflictError`, `ExternalError`, `TimeoutError`).
    - All services return `Result<T, ServiceError>`.
    - _Requirements: 2.2, 3.7, 4.3, 5.5, 11.4_

  - [ ]* 3.4 Property test: audit append-only
    - **Property 7: Audit append-only**
    - **Validates: Requirements 19.5**
    - Generate arbitrary audit rows, insert, then attempt random UPDATE and DELETE ops; the DB must raise for every mutation.

- [ ] 4. Implement core cross-cutting services
  - [ ] 4.1 Implement `AuditService`
    - Append-only writes with 3-retry exponential backoff on failure and a critical notification to Super_Admin after final failure.
    - Search API (Super_Admin only) supports actor, target entity type, action type, and timestamp range with a max 366-day span.
    - _Requirements: 19.1, 19.2, 19.3, 19.4, 19.6, 19.7, 19.8_

  - [ ] 4.2 Implement `AuthService` with PBKDF2 hashing and session lifecycle
    - `hash(password, salt)` uses PBKDF2-HMAC-SHA256 with 210 000 iterations and a 16-byte random salt.
    - `login` handles the 5-attempts-in-15-minutes lockout with 15-minute cooldown, and reset-on-success.
    - Password reset issues a single-use 30-minute token; unknown-email requests return the same success response.
    - 30-minute inactivity timeout; explicit logout clears cached credentials.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.6, 1.7, 1.8, 1.9, 1.10_

  - [ ]* 4.3 Property test: no plaintext passwords
    - **Property 11: No plaintext passwords**
    - **Validates: Requirements 1.10**
    - For random passwords, `AuthService.hash` output never contains the plaintext substring and the stored `password_hash` column never equals the plaintext.

  - [ ] 4.4 Implement `RbacService` and route guards
    - Exactly four roles (Super_Admin, Manager, Cashier, Ticket_Operator); Super_Admin bypasses all other restrictions.
    - Permission checks enforced both at `GoRouter` route guards and inside every service method.
    - `assignRole` rejects any role higher than the assigner's own (Property 8 site).
    - _Requirements: 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, 2.7, 2.8, 2.9, 2.10_

  - [ ]* 4.5 Property test: RBAC monotonicity
    - **Property 8: RBAC monotonicity**
    - **Validates: Requirements 2.10, 15.4**
    - For random (granter_role, target_role) pairs, `StaffService.assignRole` succeeds if and only if the target role is contained in the granter's permission set.

  - [ ] 4.6 Implement `SessionProvider` and `AuthProvider` (Riverpod)
    - `SessionProvider` (Notifier) exposes the current user and their permissions; `AuthProvider` (AsyncNotifier) drives login/logout.
    - Session data is in-memory only and cleared on process exit.
    - _Requirements: 1.8, 1.9_

- [ ] 5. Auth screens (Login, Forgot Password)
  - [ ] 5.1 Build Login screen with the reference-style centered glass pane
    - 480x560 pane on `park_gate.jpg`, Instrument Serif hero, two `GlassField`s, primary "Sign in", ghost "Forgot password".
    - Failed-attempt inline error; account-locked countdown chip.
    - _Requirements: 1.1, 1.2, 1.3_

  - [ ] 5.2 Build Forgot Password screen
    - Single email `GlassField`, submit resolves to a confirmation `GlassCard` and ghost "Back to sign in".
    - Same success response for known/unknown emails.
    - _Requirements: 1.5, 1.6, 1.7_

  - [ ]* 5.3 Unit tests for Auth flows
    - Test login success, wrong password, lockout after 5 attempts, unlock after 15 minutes, password reset expiry, session inactivity timeout.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.7, 1.8_

- [ ] 6. Ride management
  - [ ] 6.1 Implement `RideService` (CRUD, soft-delete, validation)
    - Enforce every field bound from Requirement 4.2 and the image constraints from 4.6/4.8.
    - Soft-delete preserves historical Bookings.
    - Record every create/update/delete to `AuditService` with field-level changes.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 4.8, 4.9_

  - [ ] 6.2 Build Ride Management screen
    - Search field + "Add Ride" primary button; grid of ride `GlassCard`s with image scrim, name, price, capacity, status chip, edit/delete icons.
    - Add/Edit opens `GlassDialog` with all fields including image picker and age/height/status controls.
    - _Requirements: 4.1, 4.2, 4.6, 4.7_

  - [ ]* 6.3 Unit tests for `RideService` validation
    - Table-driven tests for every field bound (empty name, capacity 0, price 1,000,000.00, image 3 MB, invalid MIME, etc.).
    - _Requirements: 4.2, 4.3, 4.8_

- [ ] 7. Coupons
  - [ ] 7.1 Implement `CouponService`
    - Create with all field bounds from 13.1-13.3 and case-insensitive uniqueness (13.8).
    - `apply(code, booking)` performs case-insensitive lookup, checks expiry and usage, returns exactly one reason code from `{not_found, expired, usage_limit_reached}`.
    - `increment(couponId)` uses a conditional UPDATE that fails if `usage_count >= usage_limit` (Property 6 site).
    - `decrement(couponId)` floors at 0.
    - _Requirements: 13.1, 13.2, 13.3, 13.4, 13.5, 13.6, 13.7, 13.8, 13.9_

  - [ ]* 7.2 Property test: coupon usage bound
    - **Property 6: Coupon usage bound**
    - **Validates: Requirements 13.6, 13.9**
    - Under concurrent increment attempts (parallel isolates or interleaved awaits), `usageCount` never exceeds `usageLimit`.

  - [ ] 7.3 Build Coupons screen
    - Grid of coupon `GlassCard`s with mono code, discount badge, expiry countdown, usage bar; desaturate expired, cross-hatch exhausted.
    - _Requirements: 13.1_

- [ ] 8. Customers (optional module)
  - [ ] 8.1 Implement `CustomerService` gated by Settings toggle
    - Field bounds per 12.2; email regex per 12.6; case-insensitive duplicate check on phone and email per 12.7.
    - When module disabled, ignore Customer data on Bookings.
    - _Requirements: 12.1, 12.2, 12.3, 12.4, 12.5, 12.6, 12.7, 12.8_

  - [ ] 8.2 Build Customers screen
    - List identical to Booking History shape; detail pane with header, loyalty ring gauge, visit history.
    - Hidden entirely when module is disabled in Settings.
    - _Requirements: 12.1, 12.2_

  - [ ]* 8.3 Unit tests for `CustomerService`
    - Test email regex, dup phone/email detection, loyalty point clamping to [0, 9,999,999], module-disabled behavior.
    - _Requirements: 12.2, 12.4, 12.6, 12.7, 12.8_

- [ ] 9. Booking totals and confirmation
  - [ ] 9.1 Implement `BookingService.computeTotals`
    - Subtotal, Tax, Discount, Final_Amount with half-up rounding to 2 decimals and 0.00 floor.
    - Reject dates before today or > 365 days ahead; per-type quantity 0..999; at least one type > 0.
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.6_

  - [ ] 9.2 Implement `BookingService.confirm` (transactional)
    - Single Drift transaction that: reserves capacity (fail if exceeded), persists Booking, generates N Tickets with sequential Visitor_Number (per booking, starts at 1) and Ticket_Number (per business day, restarts at 1), persists Payment, appends Audit entries, enqueues sync envelopes, increments Coupon usage.
    - Return `List<TicketId>` on success; on any failure the whole transaction rolls back.
    - _Requirements: 5.5, 5.7, 5.8, 5.9, 6.1, 13.6_

  - [ ]* 9.3 Property test: booking atomicity
    - **Property 2: Booking atomicity**
    - **Validates: Requirements 5.8, 6.1**
    - Inject faults at each sub-step of `BookingService.confirm`; the DB state after failure must be identical to the state before the call (no partial Booking, no partial Tickets, no capacity change).

  - [ ]* 9.4 Property test: ticket uniqueness
    - **Property 1: Ticket uniqueness**
    - **Validates: Requirements 6.1**
    - Over many random bookings across many random business days, every generated `Ticket.id` is unique and every `qr_payload` is unique.

  - [ ]* 9.5 Property test: capacity conservation
    - **Property 3: Capacity conservation**
    - **Validates: Requirements 4.9, 5.5, 9.9**
    - For random interleavings of confirm and cancel, `sum(active tickets in slot) <= ride.capacity` holds at every observable moment.

- [ ] 10. Ticket booking screen
  - [ ] 10.1 Build the three-column booking flow inside a single `GlassPane`
    - Column 1: ride tile grid with selection state.
    - Column 2: per-`TicketType` stepper rows, date picker, time-slot chip grid.
    - Column 3: subtotal / tax / discount / coupon field with "Apply" chip / final in H1 mono / primary "Take Payment" + ghost "Save Draft".
    - Collapse to a two-stage responsive layout on compact web widths without losing any primary booking action.
    - Inline red hairline errors under offending rows.
    - _Requirements: 5.1, 5.2, 5.3, 5.5, 5.6, 22.2, 22.3_

  - [ ] 10.2 Wire ride selection and totals into `bookingDraftProvider`
    - Debounce recomputation of totals to 150 ms; reflect capacity remaining live.
    - _Requirements: 5.1, 5.4_

- [ ] 11. Payments
  - [ ] 11.1 Implement `PaymentService`
    - Enforce Payment_Method set and per-field bounds (11.1, 11.2).
    - Split payments: 2..5 entries, each amount > 0.00, sum == Final_Amount at 2 decimals (11.3, 11.4).
    - Zero-amount bookings accept a single 0.00 record (11.5).
    - Refund and Void rules per 11.6, 11.7, 11.8, 11.9.
    - _Requirements: 11.1, 11.2, 11.3, 11.4, 11.5, 11.6, 11.7, 11.8, 11.9_

  - [ ]* 11.2 Property test: split payment sum
    - **Property 5: Split payment sum**
    - **Validates: Requirements 11.3, 11.4**
    - For random split payment inputs, `PaymentService.record` accepts iff the sum equals Final_Amount at 2-decimal precision and every entry > 0 and count in [2,5].

  - [ ] 11.3 Build Payment dialog
    - `GlassDialog` with method chips, per-method input, Split Payment toggle adding up to 5 rows, running sum vs. Final_Amount (mono, green when equal, red otherwise), primary "Charge {amount}".
    - _Requirements: 11.1, 11.3, 11.4_

- [ ] 12. Thermal printer integration
  - [ ] 12.1 Implement `ThermalPrinterService` transports (USB, LAN, Bluetooth)
    - 15-second discovery per transport, 10-second connect timeout on print, 30-second timeout on Test Print with no offline-notification side effect.
    - Auto_Cut, Logo, Footer_Message settings, paper widths 58/80 mm.
    - Persist all settings and apply on next print.
    - Expose only the transports available on the current runtime platform; on web, hide unsupported USB/Bluetooth options and preserve supported LAN / browser-print flows.
    - Raise `Printer_Offline` and `Low_Paper` notifications via `NotificationService`.
    - _Requirements: 7.1, 7.2, 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 22.5_

  - [ ] 12.2 Build Printer Settings screen
    - USB / LAN / Bluetooth segmented control, discovered-printer list with radio selection, right sidebar `GlassCard` for paper-width pill toggle, Auto_Cut/Logo switches, Footer_Message text area, Test Print primary button.
    - Unsupported transport choices must be hidden or disabled with guidance on web.
    - _Requirements: 7.2, 7.3, 7.4, 7.5, 7.7, 7.8, 22.5_

  - [ ]* 12.3 Unit tests for `ThermalPrinterService` timeouts and settings persistence
    - Fake transports that time out, refuse connection, return low-paper signals; assert notifications raised, print status returned, settings survive restart.
    - _Requirements: 7.5, 7.6, 7.9, 7.10_

- [ ] 13. Multi-ticket printing
  - [ ] 13.1 Implement `TicketPrintService.printBatch`
    - Send exactly N separate print jobs, one per Ticket, in order.
    - Per-ticket 30-second timeout; failures mark that Ticket "unprinted" and leave status Valid.
    - Batch continues after per-ticket failures; batch stops sending new jobs when the printer goes offline mid-batch, marking remaining tickets "unprinted".
    - Every print and reprint records an audit entry.
    - _Requirements: 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 6.8, 6.9_

  - [ ] 13.2 Implement ticket receipt rendering
    - ESC/POS commands for Ticket_ID, QR_Code, Ride name, date, time slot, Ticket_Type, unit price, Ticket_Number, Visitor_Number; add "REPRINT" marker for reprints.
    - _Requirements: 6.3, 6.8_

  - [ ] 13.3 Build the multi-ticket print progress dialog
    - Full-screen `GlassDialog` with vertical stack of ticket previews, progress bar `Printing X of N…`, green check on success, red bar + "Reprint" chip on failure, sticky bottom `Reprint failed / Print all again / Done`.
    - _Requirements: 6.4, 6.5, 6.6, 6.7_

- [ ] 14. Ticket verification
  - [ ] 14.1 Implement `VerificationService.verify`
    - Order of checks: decode QR → lookup by id → status Valid → date == today → assigned ride == current ride → mark Used + audit.
    - Exhaustive result enum covering NotFound, InvalidQR, AlreadyUsed, Cancelled, Expired, NotYetValid, WrongRide, VerificationError, Admit.
    - Fail safe: any exception path returns `Admission Denied` (Property 9 site).
    - _Requirements: 8.1, 8.2, 8.3, 8.4, 8.5, 8.6, 8.7, 8.8, 8.9, 8.10, 8.11_

  - [ ]* 14.2 Property test: verification fail-safe
    - **Property 9: Verification fail-safe**
    - **Validates: Requirements 8.11**
    - For random `(ticketState, currentRide, currentDate, injectedFault)` inputs, no permutation returns an `Admit` outcome when a fault is injected in any dependency.

  - [ ] 14.3 Build Verification screen
    - Split screen: left webcam feed with QR crosshair; right status word (VALID / USED / EXPIRED / WRONG RIDE / …) in Instrument Serif colored by status token, plus mono Ticket_ID / Ride / Date / Visitor #.
    - Bottom secondary input: `GlassField` "Enter Ticket Number" + ghost "Verify".
    - Green-glow primary `Admit` on Valid; 200 ms particle burst on admit tap.
    - _Requirements: 8.1, 8.2, 8.3, 8.4_

- [ ] 15. Checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

- [ ] 16. Booking history, refunds, cancellations
  - [ ] 16.1 Implement `BookingService` search, reprint, refund, cancel, view-details
    - Search requires at least one filter; conjunction match; page size 50; sorted by createdAt desc.
    - Refund on Booking with only Valid/Cancelled tickets → reverse Payment, set tickets to Cancelled, audit.
    - Refund on a Booking with any Used ticket requires Manager/Super_Admin approval and audits the approval.
    - Cancel with no Used tickets → set all to Cancelled, release capacity, audit, decrement coupon usage.
    - `viewDetails` returns Booking header + tickets (sorted Visitor_Number asc) + payments + audit entries (sorted timestamp desc).
    - _Requirements: 9.1, 9.2, 9.3, 9.4, 9.5, 9.6, 9.7, 9.8, 9.9, 9.10, 9.11, 9.12_

  - [ ] 16.2 Build Booking History screen
    - Filter row (`GlassChip`s: Ticket #, Customer, Ride, Date), each opens a small `GlassDialog` for input.
    - Table inside `GlassPane` with sticky header, mono amounts/IDs; hover reveals View / Reprint / Refund / Cancel icons.
    - View opens a `GlassDialog` with booking header, ticket list, payments, audit trail.
    - _Requirements: 9.1, 9.4, 9.6, 9.11_

  - [ ]* 16.3 Unit tests for refund and cancel flows
    - Cover partial refund failure states (11.6/9.8), Used-ticket refund requiring approval, cancel releasing capacity, coupon-usage decrement, RBAC denials.
    - _Requirements: 9.6, 9.7, 9.8, 9.9, 9.10, 13.7_

- [ ] 17. Sales management and reports
  - [ ] 17.1 Implement `ReportService` aggregations
    - Daily/Monthly/Yearly, Ride-wise, Cashier-wise, Payment-wise, Discount, Ride Revenue, Cash, Ticket, Operator, Refund.
    - Enforce all date-range validations (span, ordering, historic bounds) per 10.7, 14.3.
    - Zero-row results return empty-state indicator, not error.
    - Deny Cashier/Ticket_Operator access to Sales views.
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.7, 10.8, 10.9, 14.1, 14.2, 14.3_

  - [ ] 17.2 Implement PDF and Excel export
    - Include header block (title, filters, export timestamp, exporting user) in every export.
    - Prompt for save location; abort cleanly on cancel; remove partial files on write failure.
    - Zero-row export still writes header + column headers + "no data" row.
    - _Requirements: 14.4, 14.5, 14.6, 14.7, 14.8_

  - [ ] 17.3 Build Sales Management screen
    - Glass tab pill `Daily / Monthly / Ride / Cashier / Payment / Discount`; each tab renders a `GlassCard` table + small chart; empty state illustration when zero rows.
    - _Requirements: 10.1, 10.2, 10.3, 10.4, 10.5, 10.6, 10.8_

  - [ ] 17.4 Build Reports screen
    - Left `GlassRail` on "Reports"; picker column of `GlassCard` rows; right side renders selected report with header, filters, date-range picker, table, optional chart.
    - Floating primary "Export" button opens PDF/Excel menu.
    - _Requirements: 14.1, 14.2, 14.4_

  - [ ]* 17.5 Unit tests for `ReportService` date validation
    - Table-driven tests for span > 366 days, start > end, start > 5 years ago.
    - _Requirements: 10.7, 14.3_

- [ ] 18. Dashboard
  - [ ] 18.1 Implement `DashboardService`
    - KPIs: Today's_Sales, Tickets_Sold, Visitors_Today, Active_Bookings, Cash_Collection, Refunds, Peak_Hours, Ride_Wise_Revenue, Payment_Summary.
    - Charts: 30-day Daily_Sales, 12-month Monthly_Revenue, MTD Ride_Popularity.
    - 10 most recent transactions with the specified tiebreaker rule.
    - Refresh affected values within 10 s of underlying change via Riverpod invalidation.
    - Ticket_Operator sees only Tickets_Sold, Active_Bookings, Recent_Transactions (own).
    - Per-element error state that preserves last-known value; zero-state indicator on empty data.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8_

  - [ ] 18.2 Build Dashboard screen
    - Instrument Serif hero + subtitle; two-row KPI grid; two-side charts row + full-width Ride Popularity; right column Recent Transactions list.
    - Role-based stripped view for Ticket_Operator.
    - _Requirements: 3.1, 3.2, 3.3, 3.4, 3.6_

  - [ ]* 18.3 Unit tests for `DashboardService` aggregations
    - Test tiebreaker rule for Recent Transactions, timezone-based business-day boundary, per-role visibility.
    - _Requirements: 3.1, 3.3, 3.6_

- [ ] 19. Staff and shift management
  - [ ] 19.1 Implement `StaffService`
    - Create/update/deactivate staff with all field bounds and case-insensitive username uniqueness.
    - `assignRole` enforces Property 8 monotonicity and Manager-cannot-manage-Manager/Super_Admin rule.
    - Deactivate terminates active sessions within 2 s and blocks future logins.
    - Force password change on first login.
    - Audit every action.
    - _Requirements: 2.5, 2.6, 15.1, 15.2, 15.3, 15.4, 15.5, 15.6_

  - [ ] 19.2 Build Staff Management screen
    - Left list of `GlassCard` rows with avatar/name/role chip + "Add Staff" primary; right pane form for create/edit with role dropdown, deactivate switch.
    - _Requirements: 15.1, 15.3, 15.5_

  - [ ] 19.3 Implement `ShiftService`
    - Prevent starting a new shift while one is Open for the same Cashier.
    - Open/close with validated Opening_Cash/Closing_Cash (0.00..999,999.99, ≤2 decimals).
    - Track Cash_Sales and Cash_Refunds attribution during Open shift.
    - Close computes Cash_Difference = Closing - (Opening + Cash_Sales - Cash_Refunds), rounded half-up; stored, never re-derived (Property 4 site).
    - Reject any mutation of a Closed shift.
    - _Requirements: 16.1, 16.2, 16.3, 16.4, 16.5, 16.6, 16.7_

  - [ ]* 19.4 Property test: money conservation per shift
    - **Property 4: Money conservation per shift**
    - **Validates: Requirements 16.3**
    - For random sequences of cash payments and refunds during an Open shift, the stored `cashDifference` at close satisfies the money-conservation equation for every closed shift.

  - [ ] 19.5 Build Shift dialogs
    - Start-of-shift: `GlassDialog` with Instrument Serif "Start of Shift", operator name, Opening_Cash field, primary "Open Register".
    - End-of-shift: three tiles (Opening, Cash_Sales, Cash_Refunds computed live), Closing_Cash field, Cash_Difference tile colored green when zero/red otherwise, primary "Close Register" disabled until Closing_Cash entered.
    - _Requirements: 16.1, 16.3_

- [ ] 20. Notifications
  - [ ] 20.1 Implement `NotificationService`
    - Emit Low_Paper (17.1), Printer_Offline (17.2), Ride_Closed to all active sessions (17.3), Daily_Summary within 60 s of business-day end (17.4).
    - Dismiss removes from active list and records dismissed_at within 1 s; failed removal retains alert and surfaces retry indicator.
    - _Requirements: 17.1, 17.2, 17.3, 17.4, 17.5, 17.6_

  - [ ] 20.2 Build Notifications side panel
    - 360 px `GlassPane` slide-out on the right, grouped by Printer / Rides / System, each row a `GlassCard` with icon, title, timestamp, "Dismiss" ghost, unread green dot.
    - _Requirements: 17.1, 17.5_

- [ ] 21. Settings, backup/restore, and audit UI
  - [ ] 21.1 Implement `SettingsService`
    - Persist Company_Logo, Company_Name, Receipt_Footer, Tax_Rate, Currency, Language with the exact bounds in 18.1-18.3.
    - Language change applies within 2 s to all displayed strings in the current session; reject unsupported languages.
    - Backup writes single file + audits; failed backups clean up partial output and audit the failure.
    - Restore validates structure and content; both must succeed before replacing DB/config; audit success/failure.
    - _Requirements: 18.1, 18.2, 18.3, 18.4, 18.5, 18.6, 18.7, 18.8, 18.9_

  - [ ] 21.2 Build Settings screen
    - Vertical sections: Company (logo picker, name, footer), Tax & Currency, Language, Backup & Restore (two large primary buttons + "Last backup: X" caption).
    - Include toggle for Customer_Service module.
    - _Requirements: 12.1, 18.1, 18.4, 18.6, 18.8_

  - [ ] 21.3 Build Audit Logs screen (Super_Admin only)
    - RBAC route guard denies non-Super_Admin.
    - Filter bar: actor picker, action multi-select, entity multi-select, date range picker (max 366 days), free-text search.
    - Full-width table with mono timestamp, Actor, Action, Target Entity, Target ID, Outcome, Details.
    - _Requirements: 19.6, 19.7_

- [ ] 22. Offline mode and synchronization
  - [ ] 22.1 Implement `SyncService`
    - Triggers on each write enqueue a `SyncEnvelope` with sync_status pending within 2 s.
    - On connectivity restored, push envelopes strictly in createdAt asc order (Property 10 site); mark synchronized on 2xx ack within 5 s.
    - Batch push_failure stops further pushes and requires manual Super_Admin retry.
    - Record-level validation failure marks sync_failed with the returned error and notifies Super_Admin within 60 s.
    - Ticket_ID conflict → mark conflict_pending, preserve local, block further sync for that record.
    - Update connectivity indicator within 5 s of state change.
    - _Requirements: 20.1, 20.2, 20.3, 20.4, 20.5, 20.6, 20.7, 20.8_

  - [ ]* 22.2 Property test: sync ordering
    - **Property 10: Sync ordering**
    - **Validates: Requirements 20.3, 20.5**
    - For random sequences of local writes with mixed success/failure responses from a fake remote, envelopes are pushed strictly in createdAt asc order and pushing stops at the first batch failure.

  - [ ] 22.3 Build Sync Center dialog and Status Bar wiring
    - Wire `GlassStatusBar` connectivity dot, pending count, printer state, active shift name to live providers.
    - Failure banner drops from status bar with "Open Sync Center" ghost → `GlassDialog` listing failed/conflict records with per-record actions (Retry, Resolve, Discard).
    - _Requirements: 20.5, 20.6, 20.7, 20.8_

- [ ] 23. Admin panel
  - [ ] 23.1 Build Admin Panel hub
    - Super_Admin-only left rail listing Users, Rides, Bookings, Sales, Reports, Printers, Settings, Audit, Sync.
    - Each entry routes to the existing feature screen with an admin filter applied (e.g. Bookings shows all cashiers, not just current user).
    - Filter/search inputs enforced ≤200 chars and messages for invalid / too-long / no-match cases.
    - Route guard denies non-Super_Admin with an unauthorized response.
    - Every create/update/delete inside admin views must record an audit entry before returning.
    - _Requirements: 21.1, 21.2, 21.3, 21.4, 21.5, 21.6_

- [ ] 24. Global wiring
  - [ ] 24.1 Configure GoRouter with route groups and guards
    - Routes: `/auth/login`, `/auth/forgot`, `/dashboard`, `/rides`, `/booking`, `/tickets/verify`, `/history`, `/sales`, `/reports`, `/customers`, `/coupons`, `/staff`, `/shift`, `/settings`, `/audit`, `/admin`, `/printer`, `/notifications`.
    - Route groups drive `BackgroundScene` variant selection (Auth → gate, Dashboard/Reports → hero, Rides/Booking/Tickets → canopy, Printer/Settings/Admin → dusk).
    - Configure clean web URLs and route restoration so the same route map works on desktop and web.
    - RBAC guards at every non-auth route.
    - _Requirements: 2.2, 2.3, 21.2, 22.1, 22.6_

  - [ ] 24.2 Global error handling and crash log
    - Global `Zone` handler catches uncaught errors, shows a `GlassDialog`, writes to `AppData\ParkPass\crash\*.log` on Windows, and records equivalent browser-console and remote-log diagnostics on web.
    - _Requirements: 3.7_

  - [ ] 24.3 Wire providers and finalize `main.dart`
    - Initialize DB, Session/Auth/Rbac/Sync/Notification providers, printer status listener, conditional desktop-only window manager, and web bootstrap, then hand off to `GoRouter`.
    - _Requirements: 20.1, 20.8, 22.1, 22.6_

  - [ ]* 24.4 Integration tests for the two critical flows
    - Full flow 1: login → book → pay → print N tickets → verify one → refund the booking → audit trail visible.
    - Full flow 2: go offline → book & print → come online → SyncService pushes in order → conflict on one record → Super_Admin resolves.
    - Add smoke coverage for desktop and web shells, including responsive navigation and platform-specific printer availability.
    - _Requirements: 5.8, 6.1, 6.2, 8.4, 9.6, 19.1, 20.1, 20.3, 20.7, 22.1, 22.5, 22.6_

- [ ] 25. Final checkpoint - Ensure all tests pass
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- Tasks marked with `*` are optional and can be skipped for a faster MVP; every one of them is a property or unit test.
- Each task references specific requirements (granular sub-requirements) for traceability.
- Property test sub-tasks reference the property number from the design's Correctness Properties section and the requirement clause number they validate.
- Checkpoints (tasks 15 and 25) provide incremental validation breakpoints.
- The design uses Flutter / Dart from a shared desktop + web codebase, so no language selection was needed.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["2.1", "3.1", "3.2", "3.3"] },
    { "id": 1, "tasks": ["2.2", "3.4", "4.1", "4.2"] },
    { "id": 2, "tasks": ["2.3", "4.3", "4.4", "4.6"] },
    { "id": 3, "tasks": ["2.4", "2.5", "4.5", "5.1", "5.2", "6.1", "7.1", "8.1", "12.1", "20.1", "21.1"] },
    { "id": 4, "tasks": ["5.3", "6.2", "6.3", "7.2", "7.3", "8.2", "8.3", "9.1", "11.1", "12.2", "12.3", "20.2", "21.2", "21.3", "22.1"] },
    { "id": 5, "tasks": ["9.2", "11.2", "13.1", "13.2", "14.1", "16.1", "17.1", "18.1", "19.1", "19.3", "22.2", "22.3"] },
    { "id": 6, "tasks": ["9.3", "9.4", "9.5", "10.1", "11.3", "13.3", "14.2", "14.3", "16.2", "16.3", "17.2", "18.2", "19.2", "19.4", "19.5"] },
    { "id": 7, "tasks": ["10.2", "17.3", "17.4", "17.5", "18.3", "23.1"] },
    { "id": 8, "tasks": ["24.1", "24.2", "24.3"] },
    { "id": 9, "tasks": ["24.4"] }
  ]
}
```

## Workflow Completion

This workflow produced the design and planning artifacts only. Implementation has not been started.

To begin executing tasks:
- Open `.kiro/specs/park-pass-desktop/tasks.md`.
- Click "Start task" next to any task item to have Kiro implement it.

Recommended order:
1. Start with task 1 (project shell) to make sure Windows and web targets build.
2. Then wave 0 tasks (theme tokens, DB tables, models, Result type).
3. Continue through the waves; optional tests can be enabled once the corresponding production code is in place.
