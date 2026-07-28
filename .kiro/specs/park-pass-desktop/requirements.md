# Requirements Document

## Introduction

ParkPass is a cross-platform Flutter application for Windows desktop and modern web browsers that provides end-to-end amusement park management and ticketing capabilities. The system supports role-based operators (Super Admin, Manager, Cashier, Ticket Operator) and covers the full operational workflow from ride configuration and ticket booking through multi-ticket thermal printing, QR-based verification, sales reporting, shift and cash management, and offline-tolerant data synchronization.

Key differentiators of the system are:

- Multi-ticket printing: for a single booking with quantity N, N separate physical receipts are generated and printed, each with its own Ticket ID and QR code.
- Thermal printer integration over USB, LAN, and Bluetooth with configurable paper widths and cut behavior.
- Role-based access control across all modules with a full audit trail.
- Offline mode with local persistence and automatic synchronization when connectivity is restored.
- A liquid-glass visual system that preserves the same premium operator experience across desktop and web layouts.

## Glossary

- **ParkPass**: The cross-platform desktop and web application described in this document.
- **Desktop_Client**: The Windows desktop runtime of ParkPass with full native window management and device integration.
- **Web_Client**: The browser-based runtime of ParkPass delivered through Flutter Web for modern Chromium-class browsers.
- **Responsive_Layout**: A layout strategy that adapts navigation, pane widths, and grid density to the available viewport while preserving feature parity.
- **Auth_Service**: The subsystem responsible for authentication, session management, and password recovery.
- **RBAC_Service**: The subsystem that enforces role- and permission-based authorization on user actions.
- **User_Role**: One of Super_Admin, Manager, Cashier, or Ticket_Operator. Each role has a distinct permission set.
- **Super_Admin**: A User_Role with unrestricted access to all modules and settings.
- **Manager**: A User_Role that can manage rides, staff, pricing, coupons, and reports but cannot modify system-level Settings restricted to Super_Admin.
- **Cashier**: A User_Role that can process bookings, take payments, issue refunds within limits, and run and close shifts.
- **Ticket_Operator**: A User_Role that can create bookings, print tickets, and verify tickets, but cannot issue refunds or modify rides.
- **Dashboard_Service**: The subsystem that aggregates operational KPIs and chart data for display on the dashboard.
- **Ride_Service**: The subsystem that manages the Ride catalog and per-ride configuration.
- **Ride**: A park attraction with attributes including name, capacity, price, duration, status, image, age restriction, and height restriction.
- **Booking_Service**: The subsystem that creates, retrieves, cancels, and refunds Bookings.
- **Booking**: An operator-created transaction that groups one or more Tickets for one Ride, date, and time slot for a single customer purchase.
- **Ticket**: A single admission record generated per unit of Booking quantity, uniquely identified by a Ticket_ID and bound to a QR_Code.
- **Ticket_ID**: A globally unique identifier assigned to each Ticket.
- **QR_Code**: A machine-readable code encoding the Ticket_ID used at ride entry for verification.
- **Ticket_Type**: One of Adult, Child, or VIP, each with its own configured price.
- **Ticket_Print_Service**: The subsystem that renders and dispatches Ticket receipts to a thermal printer.
- **Thermal_Printer_Service**: The subsystem that manages connections to and prints on USB, LAN, and Bluetooth thermal printers.
- **Verification_Service**: The subsystem that validates Tickets via QR_Code scan or Ticket_Number lookup and updates Ticket status.
- **Ticket_Status**: One of Valid, Used, Expired, or Cancelled.
- **Payment_Service**: The subsystem that records payments, refunds, voids, and split payments.
- **Payment_Method**: One of Cash, Card, JazzCash, EasyPaisa, or Bank_Transfer.
- **Customer_Service**: The optional subsystem that stores customer profiles, visit history, membership, and loyalty points.
- **Coupon_Service**: The subsystem that manages promo codes and validates their application to Bookings.
- **Report_Service**: The subsystem that produces daily, monthly, yearly, and category-specific reports and exports them to PDF or Excel.
- **Staff_Service**: The subsystem that manages employee accounts and their permissions.
- **Shift_Service**: The subsystem that tracks operator shifts, opening cash, closing cash, and cash differences.
- **Notification_Service**: The subsystem that raises operational alerts to users.
- **Settings_Service**: The subsystem that stores company profile, receipt formatting, tax, currency, language, backup, and restore configuration.
- **Audit_Service**: The subsystem that records an immutable log of security- and money-relevant actions.
- **Sync_Service**: The subsystem that persists data locally when offline and synchronizes with the remote store when online.
- **Admin_Panel**: The Super_Admin-only interface for managing users, rides, bookings, sales, reports, printers, and settings.
- **Session**: An authenticated user context established after successful login and terminated on logout or expiry.
- **Final_Amount**: The payable amount for a Booking equal to Subtotal plus Tax minus Discount.
- **Subtotal**: The sum over all Tickets in a Booking of unit_price times quantity per Ticket_Type.
- **Tax**: The monetary amount computed from the Subtotal using the configured tax rate.
- **Discount**: The monetary amount deducted from the Subtotal, from a Coupon or manual adjustment.
- **Cash_Difference**: Closing_Cash minus (Opening_Cash plus Cash_Sales minus Cash_Refunds) at shift end.

## Requirements

### Requirement 1: Authentication and Session Management

**User Story:** As a park employee, I want to log in with credentials tied to my role, so that I can access the features I am authorized to use.

#### Acceptance Criteria

1. WHEN a user submits a username of length 1 to 64 characters and a password of length 8 to 128 characters, THE Auth_Service SHALL authenticate the credentials against the user store within 3 seconds and, on success, establish a Session bound to the user's assigned User_Role.
2. IF submitted credentials do not match any active user record, THEN THE Auth_Service SHALL reject the login, increment the failed-attempt counter for that username, and return an error message that does not indicate whether the username or the password was incorrect.
3. WHEN five consecutive failed login attempts occur for the same username within a 15-minute window, THE Auth_Service SHALL lock the account for 15 minutes and reject further authentication attempts for that username during the lock period.
4. WHEN a lock period expires or an authentication attempt succeeds for a locked-then-unlocked username, THE Auth_Service SHALL reset the failed-attempt counter for that username to zero.
5. WHEN a user submits a password reset request with a registered email, THE Auth_Service SHALL send a single-use password reset link to that email that expires 30 minutes after issuance.
6. WHEN a user submits a password reset request with an email that is not registered, THE Auth_Service SHALL return the same success response as for a registered email and SHALL NOT send any reset link.
7. IF a password reset link is used after its 30-minute expiry or after it has already been used once, THEN THE Auth_Service SHALL reject the reset and require a new reset request.
8. WHEN a Session has received no authenticated request for 30 consecutive minutes, THE Auth_Service SHALL terminate the Session and require re-authentication on the next request.
9. WHEN a user selects logout, THE Auth_Service SHALL terminate the Session and clear cached credentials from memory.
10. THE Auth_Service SHALL store passwords using a salted one-way hash and SHALL NOT store plaintext passwords.

### Requirement 2: Role-Based Access Control

**User Story:** As a Super Admin, I want each User Role to have a defined permission set, so that employees can only perform actions appropriate to their role.

#### Acceptance Criteria

1. THE RBAC_Service SHALL define exactly four User_Roles and no others: Super_Admin, Manager, Cashier, and Ticket_Operator.
2. IF a user attempts an action outside the permission set of the user's User_Role, THEN THE RBAC_Service SHALL deny the action, make no change to any persisted data related to the attempted action, and return an authorization-failure response indicating the action was unauthorized.
3. THE RBAC_Service SHALL grant Super_Admin permission to perform every action defined for Manager, Cashier, and Ticket_Operator and to access the following modules and no others as a Super_Admin-exclusive set: Settings, Staff_Service, Audit_Service, and Admin_Panel.
4. WHEN the RBAC_Service evaluates any access check for a user whose User_Role is Super_Admin, THE RBAC_Service SHALL grant the access regardless of any other restriction configured in the RBAC_Service.
5. THE RBAC_Service SHALL grant Manager permission to create, update, and delete Rides and Coupons, to create, update, and delete Staff accounts whose assigned User_Role is Cashier or Ticket_Operator, and to view all Reports.
6. IF a user with User_Role Manager attempts to create, update, or delete a Staff account whose assigned User_Role is Super_Admin or Manager, THEN THE RBAC_Service SHALL reject the operation, leave the target Staff account unchanged, and return an authorization-failure response indicating the target role is outside the Manager's permission set.
7. THE RBAC_Service SHALL grant Cashier permission to create Bookings, take Payments, issue Refunds whose amount is greater than or equal to 0.00 and less than or equal to the Cashier refund limit configured by a Super_Admin, and open and close Shifts owned by the same Cashier.
8. IF a Cashier attempts to issue a Refund whose amount exceeds the Cashier refund limit configured by a Super_Admin, THEN THE RBAC_Service SHALL reject the Refund, leave the associated Payment and Booking state unchanged, and return an authorization-failure response indicating the refund limit was exceeded.
9. THE RBAC_Service SHALL grant Ticket_Operator permission to create Bookings, print Tickets, and verify Tickets, and SHALL deny Ticket_Operator any permission to take Payments, issue Refunds, or manage Staff accounts.
10. IF a user attempts to grant to another user any permission that is not contained in the granting user's own permission set, THEN THE RBAC_Service SHALL reject the assignment, leave both the granting user's and the target user's permission sets unchanged, and return an authorization-failure response indicating the requested permission exceeds the granter's permissions.

### Requirement 3: Dashboard KPIs and Charts

**User Story:** As a Manager, I want a dashboard that summarizes today's operations and trends, so that I can monitor park performance at a glance.

#### Acceptance Criteria

1. WHEN the dashboard is opened by an authenticated user, THE Dashboard_Service SHALL display Today's_Sales, Tickets_Sold, Visitors_Today, and Active_Bookings for the current business day, where the current business day is defined as 00:00:00 through 23:59:59 in the park's configured local timezone.
2. WHEN the dashboard is opened by an authenticated user, THE Dashboard_Service SHALL display Ride_Wise_Revenue, Payment_Summary, Cash_Collection, Refunds, and Peak_Hours for the current business day.
3. WHEN the dashboard is opened by an authenticated user, THE Dashboard_Service SHALL display the 10 most recent Transactions sorted in reverse chronological order by transaction timestamp, with ties broken by transaction identifier in descending order.
4. WHEN the dashboard is opened by an authenticated user, THE Dashboard_Service SHALL render a Daily_Sales chart covering the last 30 calendar days ending on the current business day, a Monthly_Revenue chart covering the last 12 calendar months ending on the current calendar month, and a Ride_Popularity chart covering the current calendar month from day 1 through the current business day.
5. WHEN underlying data changes during an open dashboard Session, THE Dashboard_Service SHALL refresh the affected displayed values within 10 seconds of the change being persisted to the data store.
6. WHERE the user's User_Role is Ticket_Operator, THE Dashboard_Service SHALL display only Tickets_Sold, Active_Bookings, and Recent_Transactions performed by the current user, and SHALL hide all other KPIs and charts specified in criteria 1, 2, and 4.
7. IF a data source is unavailable or returns an error while loading any KPI, chart, or transaction list, THEN THE Dashboard_Service SHALL display an error indicator on the affected element, retain any previously loaded values for that element from the current Session, and continue rendering the remaining unaffected elements.
8. IF no records exist for a requested KPI, chart, or transaction list for the specified period, THEN THE Dashboard_Service SHALL display a zero value or empty-state indicator for that element without producing an error.

### Requirement 4: Ride Management

**User Story:** As a Manager, I want to manage the ride catalog, so that available rides and their attributes accurately reflect the park.

#### Acceptance Criteria

1. WHEN a Manager or Super_Admin submits a new Ride with all required attributes conforming to the bounds in criterion 2, THE Ride_Service SHALL create the Ride within 3 seconds and return the assigned Ride identifier.
2. THE Ride_Service SHALL require the following attributes on Ride creation within the bounds specified: name (1 to 100 characters), capacity (integer 1 to 10,000), ticket_price (0.00 to 999,999.99 with up to 2 decimal places), ride_duration_minutes (integer 1 to 600), status (one of Open, Closed, Maintenance), age_restriction (integer 0 to 120), and height_restriction (integer 0 to 300 centimeters).
3. IF any required attribute is missing, or any attribute value falls outside the bounds defined in criterion 2, THEN THE Ride_Service SHALL reject the Ride creation, persist no partial Ride record, and return a validation error identifying each invalid or missing field.
4. WHEN a Manager or Super_Admin updates a Ride with valid attribute values, THE Ride_Service SHALL persist the changes within 3 seconds and record the change in the Audit_Service with the acting user, Ride identifier, changed fields, and timestamp.
5. IF an update to a Ride fails to persist, THEN THE Ride_Service SHALL leave the existing Ride record unchanged, return an error indicating the update failed, and retain any audit entry already recorded for the attempt in the Audit_Service.
6. THE Ride_Service SHALL support a Ride_Image attribute storing an image up to 2 MB (2,097,152 bytes) in PNG or JPEG format.
7. WHEN a Manager or Super_Admin deletes a Ride, THE Ride_Service SHALL soft-delete the Ride within 3 seconds, retain historical Bookings referencing the Ride, and mark the Ride as unavailable for new Bookings.
8. IF a submitted Ride_Image exceeds 2,097,152 bytes or is not in PNG or JPEG format, THEN THE Ride_Service SHALL reject the Ride create or update operation, leave any existing Ride record unchanged, and return a validation error identifying the Ride_Image field.
9. WHEN a Ride status is set to Closed or Maintenance, THE Booking_Service SHALL reject new Bookings for that Ride with an unavailability error and SHALL preserve existing Bookings for that Ride.

### Requirement 5: Ticket Booking Flow

**User Story:** As a Ticket Operator, I want to create bookings with mixed ticket types and quantities, so that I can serve customer purchase requests.

#### Acceptance Criteria

1. WHEN an operator selects a Ride, a date, and a time slot and enters quantities per Ticket_Type where each Ticket_Type quantity is an integer from 0 to 999 and at least one Ticket_Type quantity is greater than zero, THE Booking_Service SHALL compute the Subtotal as the sum over each Ticket_Type of unit_price times quantity, rounded half-up to 2 decimal places.
2. THE Booking_Service SHALL compute Tax by applying the configured tax rate from the Settings_Service to the Subtotal, rounded half-up to 2 decimal places.
3. WHEN a valid Coupon is applied, THE Booking_Service SHALL compute Discount according to the Coupon's discount rule, rounded half-up to 2 decimal places; when no Coupon is applied, Discount SHALL default to 0.00.
4. THE Booking_Service SHALL compute Final_Amount as Subtotal plus Tax minus Discount, with a floor of 0.00.
5. IF the total quantity for a Ride and time slot exceeds the Ride's remaining capacity for that slot, THEN THE Booking_Service SHALL reject the Booking, leave the Ride's remaining capacity unchanged, and return a "capacity exceeded" error identifying the remaining capacity.
6. IF the selected date is before the current business day or more than 365 days after the current business day, THEN THE Booking_Service SHALL reject the Booking and return a validation error identifying the date field.
7. IF a Coupon code is applied and the Coupon fails validation per Requirement 13, THEN THE Booking_Service SHALL reject the Booking, leave the Ride's remaining capacity unchanged, and return the specific coupon-failure reason.
8. WHEN a Booking is confirmed and payment is recorded, THE Booking_Service SHALL atomically persist the Booking, decrement the Ride's remaining capacity for the time slot by the total quantity, generate one Ticket per unit of total quantity across all Ticket_Types, and return the list of Ticket_IDs.
9. WHEN Tickets are generated for a Booking, THE Booking_Service SHALL assign each Ticket a Visitor_Number sequential within the Booking starting at 1 and a Ticket_Number sequential within the current business day, where Ticket_Number restarts at 1 at the start of each business day.

### Requirement 6: Multi-Ticket Generation and Printing

**User Story:** As a Ticket Operator, I want each purchased ticket printed as its own receipt, so that each visitor holds an individually verifiable ticket.

#### Acceptance Criteria

1. WHEN a Booking is confirmed with total quantity N where N is an integer between 1 and 50 inclusive, THE Ticket_Print_Service SHALL generate exactly N distinct Tickets, each with a Ticket_ID that is unique across all Tickets in the system and a corresponding QR_Code encoding that Ticket_ID.
2. WHEN N Tickets are generated for a Booking, THE Ticket_Print_Service SHALL send exactly N separate print jobs to the configured thermal printer, one per Ticket, in sequential order.
3. THE Ticket_Print_Service SHALL render on each Ticket receipt the following fields: Ticket_ID, QR_Code, Ride name, date, time slot, Ticket_Type, unit price, Ticket_Number, and Visitor_Number.
4. IF a print job for a Ticket does not complete successfully within 30 seconds or returns a failure response from the Thermal_Printer_Service, THEN THE Ticket_Print_Service SHALL mark that specific Ticket with print status "unprinted" while retaining the Ticket in Valid status.
5. IF one or more Tickets in a batch are marked "unprinted", THEN THE Ticket_Print_Service SHALL continue processing the remaining print jobs in the batch and SHALL display to the operator the list of unprinted Ticket_IDs with a reprint action for each.
6. IF the Thermal_Printer_Service reports offline before any Ticket in a batch has been printed, THEN THE Ticket_Print_Service SHALL hold the entire print batch, retain all generated Tickets in Valid status with print status "unprinted", and display an error message to the operator indicating that the thermal printer is offline.
7. IF the Thermal_Printer_Service reports offline after at least one Ticket in the batch has been printed, THEN THE Ticket_Print_Service SHALL stop sending further print jobs, mark all remaining unprinted Tickets in the batch as "unprinted" in Valid status, and display an error message to the operator indicating the printer went offline mid-batch with the list of unprinted Ticket_IDs.
8. WHEN an operator requests a reprint of a Ticket from the Booking history, THE Ticket_Print_Service SHALL print a receipt containing the same field values as the original Ticket receipt (Ticket_ID, QR_Code, Ride name, date, time slot, Ticket_Type, unit price, Ticket_Number, Visitor_Number) with an additional "REPRINT" marker rendered on the receipt.
9. WHEN a print action or reprint action is performed for a Ticket, THE Ticket_Print_Service SHALL record an entry in the Audit_Service containing operator identifier, Ticket_ID, action type (print or reprint), and timestamp.

### Requirement 7: Thermal Printer Integration

**User Story:** As a Super Admin, I want to configure thermal printers over USB, LAN, or Bluetooth, so that operators can print tickets on the shop's hardware.

#### Acceptance Criteria

1. THE Thermal_Printer_Service SHALL support printer connections over USB, LAN, and Bluetooth transports on platforms where those transports are available, and SHALL expose only supported transports for the current runtime platform.
2. WHEN a user opens Printer Settings and selects a transport supported by the current runtime platform, THE Thermal_Printer_Service SHALL perform discovery for up to 15 seconds and list each discovered printer with its printer name truncated to 100 characters and its connection identifier.
3. IF no printers are discovered within the 15-second discovery window, THEN THE Thermal_Printer_Service SHALL present an empty printer list with an indication that no printers were found for the selected transport.
4. THE Thermal_Printer_Service SHALL allow selection of paper width from the values 58mm and 80mm.
5. WHEN the user runs Test Print, THE Thermal_Printer_Service SHALL print a fixed test page using the currently selected printer and paper width, waiting up to 30 seconds for completion, without applying the 10-second offline timeout used by regular print operations.
6. IF a Test Print does not complete within 30 seconds, THEN THE Thermal_Printer_Service SHALL abort the operation and return a failure status indicating the test print did not complete, without raising a Printer_Offline notification.
7. THE Thermal_Printer_Service SHALL support enable/disable toggles for Auto_Cut and Logo printing, and a configurable Footer_Message with length from 0 to 120 characters.
8. WHEN the user saves Printer Settings, THE Thermal_Printer_Service SHALL persist the selected transport, printer, paper width, Auto_Cut state, Logo state, and Footer_Message value, and apply them to all subsequent print requests.
9. IF the selected printer cannot be reached within 10 seconds of a print request, THEN THE Thermal_Printer_Service SHALL return an "offline" status, discard the pending print job, and raise a Printer_Offline notification via the Notification_Service.
10. WHEN a paper-low signal is received from a supported printer, THE Thermal_Printer_Service SHALL raise a Low_Paper notification via the Notification_Service.

### Requirement 8: Ticket Verification

**User Story:** As a Ticket Operator at a ride entry, I want to verify tickets by QR or number, so that only valid tickets grant admission.

#### Acceptance Criteria

1. WHEN a QR_Code is scanned successfully, THE Verification_Service SHALL look up the Ticket by decoded Ticket_ID within 2 seconds and display the current Ticket_Status.
2. IF a scanned QR_Code cannot be decoded to a Ticket_ID, THEN THE Verification_Service SHALL display "Invalid QR" and reject admission.
3. WHEN a Ticket_Number is entered in the search field, THE Verification_Service SHALL look up the Ticket assigned to that Ticket_Number for the current business day within 2 seconds and display the current Ticket_Status.
4. WHEN a Ticket with Ticket_Status Valid is verified at its assigned Ride on a date equal to the current business day, THE Verification_Service SHALL set the Ticket_Status to Used, display "Admission Granted", and record the verification event in the Audit_Service with operator, Ticket_ID, Ride, and timestamp.
5. IF a Ticket has Ticket_Status Used, THEN THE Verification_Service SHALL display "Already Used" and reject admission.
6. IF a Ticket has Ticket_Status Cancelled, THEN THE Verification_Service SHALL display "Cancelled" and reject admission.
7. IF a Ticket's date is before the current business day, THEN THE Verification_Service SHALL display "Expired" and reject admission.
8. IF a Ticket's date is after the current business day, THEN THE Verification_Service SHALL display "Not Yet Valid" and reject admission.
9. IF a verified Ticket's assigned Ride does not match the Ride at which verification is performed, THEN THE Verification_Service SHALL display "Wrong Ride" and reject admission.
10. IF a scanned or entered Ticket_ID does not exist, THEN THE Verification_Service SHALL display "Not Found" and reject admission.
11. IF the Verification_Service cannot complete a Ticket_Status check due to a data source error or timeout, THEN THE Verification_Service SHALL fail safe by rejecting admission and displaying "Verification Error".

### Requirement 9: Booking History and Actions

**User Story:** As a Cashier, I want to search bookings and take follow-up actions, so that I can support customer requests after purchase.

#### Acceptance Criteria

1. WHEN a user submits a search with at least one filter from Ticket_Number, customer name, Ride, or date, THE Booking_Service SHALL return within 3 seconds all Bookings matching the conjunction of all provided filters, sorted by Booking creation timestamp descending, paginated at 50 records per page.
2. IF a search is submitted with no filters provided, THEN THE Booking_Service SHALL reject the search and return a validation error indicating that at least one filter is required.
3. IF a search yields zero matching Bookings, THEN THE Booking_Service SHALL return an empty result set with a "no results" indicator and preserve the submitted filters.
4. WHEN a user requests Reprint on a Ticket, THE Booking_Service SHALL delegate to the Ticket_Print_Service and produce a reprint receipt bearing a "REPRINT" marker, and SHALL record the reprint action in the Audit_Service with operator, Ticket_ID, and timestamp.
5. IF the Ticket_Print_Service reports a failure during a reprint request, THEN THE Booking_Service SHALL return an error indicating the reprint failed, leave the Ticket state unchanged, and record the failure in the Audit_Service.
6. WHEN a Cashier, Manager, or Super_Admin issues a Refund on a Booking whose Tickets all have Ticket_Status of Valid or Cancelled, THE Booking_Service SHALL invoke the Payment_Service to reverse the payment, set the Ticket_Status of all associated Tickets to Cancelled, and record the Refund action in the Audit_Service with operator, Booking identifier, amount, and timestamp.
7. IF a Refund is requested by a user whose User_Role is Ticket_Operator, THEN THE Booking_Service SHALL reject the Refund and return an authorization-failure response.
8. IF one or more of the Refund sub-steps (payment reversal, ticket status update, audit record) fails while at least one has succeeded, THEN THE Booking_Service SHALL retain the Refund as complete, mark the Refund with the specific failure state, and record each step's outcome in the Audit_Service.
9. WHEN a Booking is Cancelled and none of its Tickets have Ticket_Status Used, THE Booking_Service SHALL set the Ticket_Status of all associated Tickets to Cancelled, release the reserved capacity on the associated Ride and time slot, and record the cancellation in the Audit_Service.
10. IF a Refund is requested for a Booking where any Ticket has Ticket_Status Used, THEN THE Booking_Service SHALL block the Refund until an approval is granted by a user whose User_Role is Manager or Super_Admin, and SHALL record the approval in the Audit_Service upon completion.
11. WHEN a user selects View Details on a Booking, THE Booking_Service SHALL display the Booking header, all associated Tickets with their current Ticket_Status, all payment records, and all audit entries for the Booking, with Tickets sorted by Visitor_Number ascending and audit entries sorted by timestamp descending.
12. IF a View Details request references a Booking identifier that does not exist or is not accessible to the requesting user, THEN THE Booking_Service SHALL return a "not found" or authorization-failure response respectively, without disclosing whether the Booking exists.

### Requirement 10: Sales Management

**User Story:** As a Manager, I want to view sales broken down by multiple dimensions, so that I can understand revenue drivers.

#### Acceptance Criteria

1. WHEN a user with User_Role Manager or Super_Admin opens Daily Sales for a selected day within the last 366 days, THE Report_Service SHALL display within 5 seconds total sales (0.00 to 999,999,999.99 with 2 decimal places), Ticket count (integer 0 or greater), and Refunds (0.00 to 999,999,999.99 with 2 decimal places) for that day.
2. WHEN a user with User_Role Manager or Super_Admin opens Monthly Sales for a selected month within the last 24 months, THE Report_Service SHALL display within 5 seconds one row per calendar day of that month containing total sales, Ticket count, and Refunds, including days with zero values.
3. WHEN a user with User_Role Manager or Super_Admin opens Ride-wise Sales for a date range whose span is at most 366 days, THE Report_Service SHALL display one row per Ride containing total sales and Ticket count for the date range.
4. WHEN a user with User_Role Manager or Super_Admin opens Cashier-wise Sales for a date range whose span is at most 366 days, THE Report_Service SHALL display one row per Cashier containing total sales, Ticket count, and Refunds for the date range.
5. WHEN a user with User_Role Manager or Super_Admin opens Payment-wise Sales for a date range whose span is at most 366 days, THE Report_Service SHALL display one row per Payment_Method containing total sales for the date range.
6. WHEN a user with User_Role Manager or Super_Admin opens the Discount Report for a date range whose span is at most 366 days, THE Report_Service SHALL display each applied Discount with Coupon code, Booking identifier, and discount amount, sorted by application timestamp descending.
7. IF a submitted date range has start date after end date, or spans more than 366 days, or contains a start date more than 5 years before the current business day, THEN THE Report_Service SHALL reject the request and return a validation error identifying the invalid range parameter.
8. IF a report query yields zero matching records for the selected filters, THEN THE Report_Service SHALL display an empty-state indicator and preserve the submitted filters without producing an error.
9. IF a user whose User_Role is Cashier or Ticket_Operator opens any Sales Management view, THEN THE RBAC_Service SHALL deny access and return an authorization-failure response.

### Requirement 11: Payment Processing

**User Story:** As a Cashier, I want to record payments in multiple methods including split payments, so that I can complete any transaction the customer presents.

#### Acceptance Criteria

1. THE Payment_Service SHALL accept Payment_Method values from the set {Cash, Card, JazzCash, EasyPaisa, Bank_Transfer} and SHALL reject any payment whose Payment_Method is not in this set with a validation error identifying the invalid Payment_Method.
2. WHEN a payment is recorded for a Booking, THE Payment_Service SHALL persist the payment amount (0.00 to 9,999,999.99 with up to 2 decimal places), Payment_Method, timestamp precise to the second in the system time zone, and operator identifier.
3. WHEN a Cashier records a Split Payment with 2 to 5 entries where each entry has a Payment_Method from the supported set and an amount strictly greater than 0.00 with up to 2 decimal places, THE Payment_Service SHALL accept the transaction if the sum of entry amounts equals the Booking Final_Amount when compared at 2 decimal places.
4. IF a Split Payment has fewer than 2 entries, more than 5 entries, any entry amount less than or equal to 0.00, or a sum of entry amounts not equal to the Booking Final_Amount at 2 decimal places, THEN THE Payment_Service SHALL reject the transaction, persist no payment records, and return a validation error identifying the specific violation.
5. WHERE the Booking Final_Amount is 0.00, THE Payment_Service SHALL accept a single payment record of 0.00 amount and complete the transaction normally.
6. WHEN a Refund is issued on a payment for an amount strictly greater than 0.00 and less than or equal to the payment's remaining refundable balance, THE Payment_Service SHALL create a Refund record referencing the original payment, decrement the daily cash totals used by Shift_Service by the refunded Cash amount, and record the Refund with timestamp and operator identifier.
7. IF a Refund is requested for an amount less than or equal to 0.00, exceeding the payment's remaining refundable balance, referencing a payment that does not exist, or referencing a payment that has already been voided, THEN THE Payment_Service SHALL reject the Refund, persist no Refund record, and return an error identifying the specific violation.
8. WHEN a Void is issued on a payment within the same business day as the original transaction as defined by the Shift_Service business-day boundary, where no prior Refund exists for that payment and the payment is not already voided, THE Payment_Service SHALL nullify the payment record and remove its contribution to the daily totals.
9. IF a Void is requested on a payment from a prior business day, or on a payment that has an existing Refund or is already voided, THEN THE Payment_Service SHALL reject the Void, leave the payment record unchanged, and return an error indicating that a Refund is required instead.

### Requirement 12: Customer Profiles (Optional Module)

**User Story:** As a Manager, I want to optionally track customers, so that I can reward repeat visitors and understand visit history.

#### Acceptance Criteria

1. WHERE the Customer_Service module is enabled in Settings, THE Booking_Service SHALL allow optionally associating a Booking with exactly one Customer record.
2. THE Customer_Service SHALL store the following Customer fields within the bounds specified: name (1 to 100 characters), phone (7 to 20 characters consisting of digits and an optional leading plus sign), email (1 to 254 characters), visit history (list of Booking references), membership status (one of None, Standard, Premium), and loyalty points (integer 0 to 9,999,999).
3. WHEN a Booking is confirmed and a Customer is associated, THE Customer_Service SHALL append the Booking to the Customer's visit history within 2 seconds of Booking confirmation.
4. WHEN a Booking is confirmed and a Customer is associated and a loyalty rule is configured, THE Customer_Service SHALL update the Customer's loyalty points according to the configured loyalty rule, clamped to the range 0 to 9,999,999.
5. IF a Booking is confirmed with an associated Customer but no loyalty rule is configured, THEN THE Customer_Service SHALL leave the Customer's loyalty points unchanged while still appending to visit history.
6. IF a Customer record is submitted with an email that does not match the pattern "local-part@domain.tld" (at least one character before "@", at least one character between "@" and ".", and at least two characters after the final "."), THEN THE Customer_Service SHALL reject the Customer record, leave any existing Customer record unchanged, return a validation error identifying the email field, and THE Booking_Service SHALL allow the Booking to proceed without a Customer association.
7. IF a Customer record is submitted whose phone or email matches an existing Customer's phone or email under case-insensitive comparison, THEN THE Customer_Service SHALL reject the creation and return an error indicating a duplicate Customer with the existing Customer's identifier.
8. WHERE the Customer_Service module is disabled, THE Booking_Service SHALL accept Bookings without a Customer association, and any Customer data submitted with a Booking SHALL be ignored and not persisted.

### Requirement 13: Coupons and Promo Codes

**User Story:** As a Manager, I want to create promo codes with limits, so that I can run promotions without abuse.

#### Acceptance Criteria

1. WHEN a Manager or Super_Admin creates a Coupon, THE Coupon_Service SHALL require all of the following fields and reject the creation with a validation error identifying the offending field if any constraint is violated: code (4 to 32 alphanumeric characters), discount_type (exactly one of Percent or Fixed), discount_value (numeric with up to 2 decimal places), expiry_date (a UTC timestamp strictly after the current UTC time at creation), and usage_limit (integer between 1 and 1,000,000 inclusive).
2. IF discount_type is Percent and discount_value is outside the range 0.01 to 100.00 inclusive, THEN THE Coupon_Service SHALL reject the Coupon with an error indicating an invalid Percent discount_value and SHALL NOT persist the Coupon.
3. IF discount_type is Fixed and discount_value is outside the range 0.01 to 999,999.99 inclusive, THEN THE Coupon_Service SHALL reject the Coupon with an error indicating an invalid Fixed discount_value and SHALL NOT persist the Coupon.
4. WHEN a Coupon code is applied to a Booking, THE Coupon_Service SHALL perform a case-insensitive match on code and validate, within 2 seconds, that the current UTC time is on or before expiry_date and that the current usage_count is strictly less than usage_limit.
5. IF a Coupon fails validation during application, THEN THE Coupon_Service SHALL reject the application and return exactly one reason code from the set {not_found, expired, usage_limit_reached}, leaving the Booking's coupon assignment unchanged.
6. WHEN a Booking using a Coupon is confirmed, THE Coupon_Service SHALL atomically increment the Coupon's usage_count by 1.
7. WHEN a Booking using a Coupon is refunded or cancelled before any Ticket associated with that Booking is Used, THE Coupon_Service SHALL decrement the Coupon's usage_count by 1, with a minimum floor of 0.
8. IF a Coupon is created with a code that matches an existing Coupon code under case-insensitive comparison, THEN THE Coupon_Service SHALL reject the creation with an error indicating a duplicate code and SHALL NOT persist the new Coupon.
9. IF a concurrent Booking confirmation would cause a Coupon's usage_count to exceed its usage_limit, THEN THE Coupon_Service SHALL reject the confirmation with a usage_limit_reached error and leave usage_count unchanged.

### Requirement 14: Reports and Export

**User Story:** As a Manager, I want to export reports as PDF or Excel, so that I can share them outside the application.

#### Acceptance Criteria

1. THE Report_Service SHALL provide Daily, Monthly, and Yearly reports covering total sales, Ticket count, and Refunds, where the period is bounded to the park's configured local timezone (00:00:00 through 23:59:59 for Daily, first through last day of the month for Monthly, January 1 through December 31 for Yearly).
2. THE Report_Service SHALL provide Ride Revenue, Cash, Ticket, Operator, and Refund reports for a user-selected date range where start date is on or before end date and the span is at most 365 days.
3. IF a submitted date range has start date after end date, or spans more than 365 days, THEN THE Report_Service SHALL reject the request and return a validation error identifying the invalid range parameter.
4. WHEN a user requests export in PDF or Excel format for a report currently displayed, THE Report_Service SHALL generate a file in the requested format containing the exact rows currently displayed and prompt the user to select a save location before writing the file.
5. WHEN the user selects a save location, THE Report_Service SHALL include as a header section in every exported report the report title, applied filters, export timestamp, and exporting user identifier.
6. IF the user cancels the save-location prompt, THEN THE Report_Service SHALL abort the export, write no file, and return control to the caller without an error.
7. IF the export write operation fails due to insufficient disk space, insufficient write permission, or file system error, THEN THE Report_Service SHALL abort the export, remove any partial output at the target location, and return an error indicating the failure cause.
8. IF a report contains zero rows for the selected filters, THEN THE Report_Service SHALL still generate the export file with the header section, column headers, and a single row containing a "no data" indicator.

### Requirement 15: Staff Management and Permissions

**User Story:** As a Super Admin, I want to create staff accounts with specific roles, so that new employees can be onboarded with correct access.

#### Acceptance Criteria

1. WHEN a Super_Admin or Manager creates a staff account, THE Staff_Service SHALL require username (3 to 32 alphanumeric characters), full name (1 to 100 characters), User_Role from the four defined values, and an initial password meeting the configured password policy, and SHALL reject creation with a validation error identifying any missing or out-of-bounds field.
2. IF a submitted username matches an existing username under case-insensitive comparison, THEN THE Staff_Service SHALL reject the creation, persist no partial record, and return an error indicating the username already exists.
3. WHEN a user with Manage_Staff permission deactivates a staff account, THE Staff_Service SHALL within 2 seconds prevent future logins for that account, terminate any active Session for that user, retain all historical audit records, and reject subsequent authentication attempts for that account with an "account deactivated" response.
4. IF a user attempts to assign a User_Role higher than the assigning user's own User_Role, THEN THE Staff_Service SHALL reject the assignment, leave the target Staff account unchanged, and return an authorization-failure response indicating the target role exceeds the assigner's permissions.
5. WHEN a staff member's User_Role is changed, THE Staff_Service SHALL persist the change and record the change in the Audit_Service with the actor, target user, previous User_Role, new User_Role, and timestamp, and the new permission set SHALL apply on the target's next successful login.
6. WHEN a staff account is successfully created, THE Staff_Service SHALL record the creation in the Audit_Service with the actor, target username, assigned User_Role, and timestamp, and SHALL require the target user to change the initial password on first successful login before any other action is permitted.

### Requirement 16: Shift Management

**User Story:** As a Cashier, I want to open and close shifts with cash reconciliation, so that end-of-shift accounting is accurate.

#### Acceptance Criteria

1. WHEN a Cashier with no currently Open Shift starts a shift and enters a valid Opening_Cash amount, THE Shift_Service SHALL create a Shift record with status Open, start timestamp precise to the second, operator identifier, and Opening_Cash amount.
2. WHILE a Shift's status is Open for a Cashier, THE Payment_Service SHALL attribute Cash payments and Cash refunds performed by that Cashier to that Shift's running totals of Cash_Sales and Cash_Refunds.
3. WHEN a Cashier ends an Open Shift and enters a valid Closing_Cash amount, THE Shift_Service SHALL compute Cash_Difference as Closing_Cash minus (Opening_Cash plus Cash_Sales minus Cash_Refunds), rounded half-up to 2 decimal places, record an end timestamp, and set the Shift status to Closed.
4. IF a Cashier attempts to start a new Shift while a Shift with status Open exists for that Cashier, THEN THE Shift_Service SHALL reject the request, create no new Shift record, and return an error containing the identifier of the currently Open Shift.
5. IF Opening_Cash or Closing_Cash is submitted with a value outside the range 0.00 to 999,999.99 inclusive, contains more than 2 decimal places, or is non-numeric, THEN THE Shift_Service SHALL reject the start or end operation, leave the Shift record unchanged, and return a validation error identifying the invalid field.
6. WHEN a Shift transitions to Closed, THE Shift_Service SHALL record the closure in the Audit_Service with the operator identifier, Shift identifier, Opening_Cash, Cash_Sales, Cash_Refunds, Closing_Cash, Cash_Difference, and end timestamp.
7. IF a modification, re-open, or re-close operation is attempted on a Shift whose status is Closed, THEN THE Shift_Service SHALL reject the operation, leave the Closed Shift record unchanged, and return an error indicating the Shift is read-only.

### Requirement 17: Notifications

**User Story:** As an operator, I want to receive alerts for operational conditions, so that I can react before they impact customers.

#### Acceptance Criteria

1. WHEN the Thermal_Printer_Service reports a low-paper signal, THE Notification_Service SHALL add a Low_Paper alert to the current operator's active alert list within 2 seconds of the signal being received.
2. WHEN the Thermal_Printer_Service reports a printer offline condition, THE Notification_Service SHALL add a Printer_Offline alert to the current operator's active alert list within 2 seconds of the condition being reported.
3. WHEN a Ride status transitions to Closed, THE Notification_Service SHALL add a Ride_Closed alert to the active alert list of every operator with an active Session within 2 seconds of the transition being persisted.
4. WHEN the business day ends per the configured business-day boundary, THE Notification_Service SHALL add a Daily_Summary alert containing totals for Sales, Tickets_Sold, and Refunds for that business day to the active alert list of every operator with an active Session within 60 seconds of the boundary.
5. WHEN a user dismisses a notification, THE Notification_Service SHALL remove the notification from the user's active alert list and record the dismissal timestamp precise to the second within 1 second.
6. IF the removal step in criterion 5 fails, THEN THE Notification_Service SHALL retain the recorded dismissal timestamp, leave the notification in the user's active alert list, and display an error indication so the user may retry.

### Requirement 18: Settings and Configuration

**User Story:** As a Super Admin, I want to configure company, receipt, tax, currency, language, and backup settings, so that the system reflects business rules.

#### Acceptance Criteria

1. THE Settings_Service SHALL store Company_Logo (image file up to 2 MB in PNG or JPEG format), Company_Name (1 to 100 characters), Receipt_Footer (0 to 500 characters), Tax_Rate (0.00 to 100.00 with up to 2 decimal places), Currency (selected from a predefined list of supported currency codes), and Language (selected from the list of supported languages) as persisted configurable fields.
2. IF Tax_Rate is set to a value outside the range 0.00 to 100.00 inclusive, or contains more than 2 decimal places, or is non-numeric, THEN THE Settings_Service SHALL reject the update, retain the previously stored Tax_Rate value unchanged, and return a validation error indicating the invalid Tax_Rate.
3. IF Company_Name is empty or exceeds 100 characters, or Receipt_Footer exceeds 500 characters, or Company_Logo exceeds 2 MB or is not in PNG or JPEG format, THEN THE Settings_Service SHALL reject the update, retain the previously stored value unchanged, and return a validation error indicating the invalid field.
4. WHEN a user triggers Backup, THE Settings_Service SHALL export the current database and configuration to the user-selected file location as a single backup file and record the Backup event with the initiating user and target location in the Audit_Service.
5. IF the Backup operation fails due to an invalid file location, insufficient write permission, or insufficient disk space, THEN THE Settings_Service SHALL abort the Backup, remove any partial output, return an error indicating the failure cause, and record the failed Backup attempt in the Audit_Service.
6. WHEN a user triggers Restore with a backup file, THE Settings_Service SHALL validate the backup file structure and content, replace the current database and configuration only if both validations succeed, and record the Restore event with the initiating user and source file in the Audit_Service.
7. IF a Restore file fails structural validation or content validation, THEN THE Settings_Service SHALL reject the Restore, leave the current database and configuration unchanged, return an error indicating which validation failed, and record the failed Restore attempt in the Audit_Service.
8. WHEN Language is changed to a supported language, THE ParkPass SHALL apply the new Language to all displayed UI strings within the current Session within 2 seconds of the change being confirmed.
9. IF Language is changed to a value not in the list of supported languages, THEN THE Settings_Service SHALL reject the update, retain the previously stored Language unchanged, and return a validation error indicating the unsupported Language.

### Requirement 19: Audit Logging

**User Story:** As a Super Admin, I want an audit log of security- and money-relevant actions, so that I can investigate incidents.

#### Acceptance Criteria

1. WHEN a Ticket print, reprint, cancellation, or refund action completes, THE Audit_Service SHALL record within 2 seconds an entry containing operator identifier, Ticket_ID, action type, outcome (success or failure), and timestamp precise to the second in UTC.
2. WHEN a Ride creation, update, or deletion action completes, THE Audit_Service SHALL record within 2 seconds an entry containing operator identifier, Ride identifier, action type, field-level changes (previous and new values for each changed field), outcome, and timestamp precise to the second in UTC.
3. WHEN a Staff account creation, role change, or deactivation action completes, THE Audit_Service SHALL record within 2 seconds an entry containing operator identifier, target user identifier, action type, change details (previous and new values), outcome, and timestamp precise to the second in UTC.
4. WHEN a Backup or Restore action completes, THE Audit_Service SHALL record within 2 seconds an entry containing operator identifier, action type, file identifier, outcome, and timestamp precise to the second in UTC.
5. THE Audit_Service SHALL make audit entries immutable after creation by rejecting any update or delete operation on an existing entry and by supporting only append writes.
6. WHERE the acting user's User_Role is Super_Admin, THE Audit_Service SHALL make audit entries searchable by operator, target entity type, action type, and timestamp range where the range span is at most 366 days, and the search interface SHALL return an empty result set when no audit entries match or exist.
7. IF an audit search is submitted by a user whose User_Role is not Super_Admin, THEN THE Audit_Service SHALL reject the request and return an authorization-failure response.
8. IF an audit write fails to persist, THEN THE Audit_Service SHALL retry the write up to 3 times with exponential backoff, and if all retries fail, SHALL raise a critical notification via the Notification_Service to Super_Admin without blocking the original action.

### Requirement 20: Offline Mode and Synchronization

**User Story:** As an operator, I want to keep selling tickets when internet is down, so that operations continue without interruption.

#### Acceptance Criteria

1. WHILE the ParkPass has no connectivity to the remote store, THE Sync_Service SHALL persist all Bookings, Tickets, Payments, and Audit entries to the local store within 2 seconds of creation and mark each such record with sync_status pending.
2. WHILE offline, THE Ticket_Print_Service SHALL continue to generate and print Tickets from data available in the local store within 5 seconds of Booking confirmation.
3. WHEN connectivity is restored, THE Sync_Service SHALL push all pending local records to the remote store in creation-timestamp order ascending.
4. WHEN the remote store returns acknowledgment for a pushed record within 5 seconds, THE Sync_Service SHALL mark that record's sync_status as synchronized.
5. IF the push operation itself fails or is interrupted after starting a batch, THEN THE Sync_Service SHALL stop further automatic pushes for that batch, mark the batch as push_failed, and require manual intervention from a Super_Admin to retry.
6. IF a record fails synchronization due to a remote validation error, THEN THE Sync_Service SHALL retain the local record, mark it with sync_status sync_failed and the returned error, and surface the failure to Super_Admin via the Notification_Service within 60 seconds.
7. IF the same Ticket_ID exists both locally and remotely with any differing field value at sync time, THEN THE Sync_Service SHALL preserve the local record, mark it with sync_status conflict_pending, block further sync for that record, and require Super_Admin resolution.
8. WHEN the connectivity state changes between online and offline, THE Sync_Service SHALL update the connectivity indicator to reflect the new state within 5 seconds.

### Requirement 21: Admin Panel

**User Story:** As a Super Admin, I want a unified admin panel, so that I can manage all system entities from one place.

#### Acceptance Criteria

1. WHEN a Super_Admin opens the Admin_Panel, THE Admin_Panel SHALL display navigation entries for each of the following management views: Users, Rides, Bookings, Sales, Reports, Printers, and Settings, with each entry linking to its corresponding view.
2. IF a user whose User_Role is not Super_Admin requests the Admin_Panel, THEN THE RBAC_Service SHALL deny access, prevent the Admin_Panel view from rendering, and return an unauthorized response indicating that Super_Admin privileges are required.
3. WHEN a Super_Admin performs a create, update, or delete action within any Admin_Panel management view, THE Audit_Service SHALL record an audit entry containing the acting user identifier, the action type, the target entity type, the target entity identifier, and the timestamp of the action, before the action's result is returned to the Admin_Panel.
4. WHEN a Super_Admin applies one or more filter or search inputs within an Admin_Panel management view, THE view SHALL query the underlying data source using those inputs and SHALL display only records that match all applied inputs within 2 seconds for data sets of up to 10,000 records.
5. IF an Admin_Panel management view fails to load or refresh its data from the underlying data source, THEN THE Admin_Panel SHALL display an error message indicating that data could not be retrieved, preserve any previously entered filter or search inputs, and provide a retry action.
6. IF a filter or search input submitted in an Admin_Panel management view is invalid, exceeds 200 characters, or produces zero matching records, THEN THE view SHALL display a message indicating the specific outcome (invalid input, input too long, or no matching records) and SHALL retain the submitted inputs for correction.

### Requirement 22: Cross-Platform Responsive Experience

**User Story:** As a park operator, I want the same ParkPass system to work on Windows desktop and web with a liquid-glass interface, so that I can use it from the counter PC or a browser without losing core functionality.

#### Acceptance Criteria

1. THE ParkPass SHALL run from a shared Flutter codebase on both Desktop_Client and Web_Client while preserving the same authenticated modules, business rules, and role-based access controls.
2. WHEN the viewport width is 1280 pixels or greater, THE ParkPass SHALL render the primary desktop layout with persistent navigation rail, multi-column content panes, and the same KPI and workflow density defined for the desktop views.
3. WHEN the viewport width is between 1024 and 1279 pixels inclusive, THE Responsive_Layout SHALL adapt multi-column screens into reduced-width arrangements by collapsing secondary panes, reducing card counts per row, and preserving access to every action without horizontal overflow.
4. THE ParkPass SHALL apply the liquid-glass design language on both Desktop_Client and Web_Client, including translucent panes, blur, hairline borders, layered background imagery, and consistent status color semantics.
5. IF a platform-specific capability is unavailable in the current runtime environment, including direct USB or Bluetooth printer access in Web_Client, THEN THE ParkPass SHALL hide or disable the unsupported option, preserve the rest of the workflow, and display guidance indicating the supported alternative for that platform.
6. WHEN the same authenticated user opens ParkPass on Desktop_Client or Web_Client, THE system SHALL present equivalent module navigation and data visibility according to the user's User_Role, except where criterion 5 limits a platform-specific capability.
