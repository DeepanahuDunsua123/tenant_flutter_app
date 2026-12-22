# Rimuksh Homes Flutter App — Handbook

## App Overview
**Rimuksh Homes** is a tenant management Flutter application for managing rent payments, maintenance issues, profile verification, and tenancy details. The app connects to a PHP backend API at `https://thinksdigital.in/tenant/api`.

---

## App Flow & Navigation

### Initial Entry Points
| Screen | Trigger | Description |
|--------|---------|-------------|
| `SplashScreen` | App launch | 2-second animation, then checks saved session |
| `OnboardingScreen` | First-time users | 3-step intro (Rent Updates, Utilities, Stay Connected) → Skip → Login |
| `LoginScreen` | New / re-login | Email → OTP verification → Dashboard/Profile Verification |

### Auth Session Flow
1. Splash calls `ProfileService.resumeSession()` 
2. If valid session → `/dashboard`; if needs verification → `/profile-verification`; if no session → `/onboarding`
3. OTP verification via `AuthService.verifyOtp()` returns `requires_verification` flag
4. `requires_verification: true` → `ProfileVerificationScreen`; `false` → `DashboardScreen`

### Main Navigation (Bottom Nav Bar)
| Icon | Label | Route |
|------|-------|-------|
| 🏠 | Home | `/dashboard` |
| 📄 | Payments | `/payments` |
| 🏗️ | Services | `/maintenance` |
| 👤 | Profile | `/profile` |

---

## Screen Catalog

### 1. SplashScreen
- Gradient background (primary → primaryDark)
- Rimuksh Homes logo with animated fade/scale
- Auto-advances based on session state

### 2. OnboardingScreen
- 3 cards with icons, titles, subtitles, descriptions
- Smooth page indicator (expanding dots)
- "Next" / "Get Started" button
- Skip → Login

### 3. LoginScreen
- Email input with validation
- "Send OTP" button (disabled during loading)
- "Need Help? Contact Property Admin" footer
- Navigates to OTP verification screen

### 4. OtpVerificationScreen *(referenced)*
- 6-digit OTP input
- Verification via API `tenant-verify.php`
- On success: stores session, routes based on `requires_verification` flag

### 5. DashboardScreen *(main screen)*
- **Top App Bar**: Tenant name + profile avatar + notification bell
- **Current Rent Card**: Amount due, status, "Pay Now" CTA
- **Room & Lease Overview**: Building, room number, address, lease period, lease badge
- **Electricity Card**: Previous/Current reading, consumed units, current bill amount, meter photo view, "Edit Reading"
- **Payment History Card**: List of recent payments, "Download Monthly Receipts" CTA
- **Bottom Nav Bar**: Home / Payments / Services / Profile

### 6. TenantProfileScreen
- Profile card with name, email, phone
- Verified badge if applicable
- Document upload status (Aadhaar, PAN, Driving License, Voter ID)
- Property & lease details (building, room, address, lease period, rent, deposit)
- Move-out request status
- Settings: Push notifications, Rent reminders, Newsletter
- Language selector
- Logout

### 7. NotificationsScreen
- Horizontal filter tabs (All, + category filters)
- List of notification cards with category icons
- "Mark all read" action
- Timestamp formatting

### 8. MaintenanceSupportScreen *(referenced from dashboard nav)*
- Issue reporting with category, priority, subject, location, up to 6 photos
- View existing issues with timeline
- Issue statuses: pending review → under review → in progress → resolved/rejected/closed

### 9. RentPaymentScreen *(referenced from dashboard + bottom nav)*
- View current bill and payment history
- Process payments
- Download receipts

### 10. MoveOutStatusScreen / MoveOutRequestScreen
- Submit move-out request
- Track status (Pending → Approved → Released → Rejected)
- View final settlement statement

### 11. ProfileVerificationScreen *(referenced from auth flow)*
- Upload ID proof + selfie
- Image compression before upload (~350KB per image)
- Server-side verification

### 12. RentReceiptDownloadScreen
- Download monthly payment receipts as PDF

---

## API Endpoints

All endpoints base: `https://thinksdigital.in/tenant/api`

### Auth Endpoints
| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/tenant-login.php` | Send OTP with `{email}` |
| POST | `/tenant-verify.php` | Verify 6-digit OTP with `{email, otp}` |
| POST | `/tenant-resend.php` | Resend OTP with `{email}` |
| POST | `/tenant-logout.php` | End session |

### Tenant Endpoints (require auth cookie/token)
| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/tenant-profile.php` | Fetch tenant profile |
| POST | `/tenant-update-profile.php` | Update name, phone, emergency contact |
| POST | `/tenant-profile.php` | Upload ID proof + selfie (multipart) |
| GET | `/tenant-announcements.php` | Fetch announcements |
| GET | `/tenant-issues.php` | Fetch maintenance issues |
| GET | `/tenant-dashboard.php` | Fetch full dashboard data |
| GET | `/tenant-payments.php` | Fetch payment history |
| POST | `/tenant-moveout.php` | Submit/move-out status |

### Multipart Field Names
- `document_type`, `document` — profile update
- `selfie` — selfie upload
- `id_proof_type`, `id_proof_number` — verification
- `id_proof_image` — ID document file
- `selfie` — selfie file
- `photos[0]...photos[5]` — issue report photos (up to 6)

### Timeout
- Standard: 30 seconds
- Multipart uploads: 120 seconds (no retry)

---

## Key Services

### `ApiClient`
- Automatic cookie & token management
- Retry logic for connection failures (not for logical errors or uploads)
- `_handleResponse()` stores cookie, token, session_id from API response
- `post()`, `get()`, `postMultipart()` methods

### `AuthService`
- `sendOtp(email)` → POST login
- `resendOtp(email)` → POST resend
- `verifyOtp(email, otp)` → POST verify, returns tenant data + `requires_verification`
- `logout()` → POST logout then clear local session

### `ProfileService`
- `fetchProfile()` → GET profile data
- `updateProfile(name, phone, emergency)` → POST update
- `verifyProfile(idProofType, idProofNumber, idProofImagePath, selfiePath)` → POST multipart with image compression
- `routeAfterVerify(verifyData)` → returns route path
- `routeAfterAuth()` → fallback routing
- `resumeSession()` → checks stored session validity

### `DashboardService`
- `fetchDashboard()` → GET dashboard, returns `DashboardData` with all sections
- `updateCurrentReading(currentReading)` → POST update electricity reading

### `IssueService`
- `fetchIssues()` → GET issues list
- `reportIssue(message, category, priority, subject, customCategory, location, photoPaths)` → POST multipart with up to 6 photos

### `NotificationService`
- `fetchNotifications()` → GET notifications
- `markRead(id)` → mark single notification read
- `markAllRead()` → mark all read

### `SessionManager`
- Shared preferences persistence for: cookie, token, email, session_id, logged-in flag
- `hasSession()` → check if any session exists
- `clear()` → wipe all auth data

---

## Core Models

| Model | Key Fields |
|-------|------------|
| `DashboardData` | tenantName, tenantEmail, tenantPhone, buildingName, roomNumber, propertyAddress, monthlyRent, currentBill, electricity, recentPayments, moveOut, unreadCount, openIssues |
| `DashboardElectricity` | previousReading, currentReading, unitsConsumed, rate, amount, meterImageUrl, currentBillAmount |
| `PaymentRecord` | monthLabel, year, amountDue, dueDate, status, method, paidAmount, referenceNumber |
| `MoveOutRequest` | id, tenantName, roomNumber, monthlyRent, status (pending/approved/released/rejected), timeline |
| `Issue` | id, tenantName, room, message, photos, category, priority, status, timeline |
| `Announcement` | id, title, message, source, priority, publishedAt, author, expiryDate |
| `TenantProfile` | data map, isVerified, name |

---

## Features Summary

### Authentication & Onboarding
- OTP-based login (no password)
- Session persistence across app restarts
- First-time onboarding flow
- Profile verification with document upload

### Dashboard & Tenancy Management
- Real-time rent status and payment tracking
- Electricity meter reading with edit capability
- Meter photo preview/interactive viewer
- Lease period and property details
- Move-out request & status tracking with settlement statements

### Maintenance & Support
- Report issues with category, priority, subject, location
- Attach up to 6 photos per issue
- Track issue status through timeline (pending → in progress → resolved/rejected)
- View announcements from property owner/system

### Profile & Settings
- Personal information (name, email, phone, address)
- Document upload and verification status (Aadhaar, PAN, Driving License, Voter ID)
- Push notification enable/disable
- Rent reminder preferences
- Language selection (English, Hindi)
- Logout

### Payments & Receipts
- View current bill and due date
- Payment history with status badges
- Download monthly receipts as PDF
- Rupee amount formatting (₹)

---

## Technical Details

### Image Compression
- Profile verification photos compressed to ≤350KB each
- Uses `image` Dart package: `encodeJpg` with quality gradient (80→20)
- Falls back to original if compression fails
- Both images sent in one multipart request

### Session Handling
- Cookie-based auth (web) + Bearer token (mobile)
- `session_id` sent as form field on every request
- Automatic cookie storage on response (`Set-Cookie` header)
- Session regeneration on login

### Error Handling
- `ApiException` with `isAuthError` getter (status 401 or "authentication" in message)
- Auth errors → clear session → redirect to login
- Network errors → user-friendly messages
- Upload errors → longer timeout, no retry

### State Management
- `setState` for local UI state
- `DashboardData` fetched once, refreshed on app resume
- Notification count badge on bottom nav bar profile icon

---

## Build & Configuration

### Environment
- API base URL: `ApiConfig.baseUrl` (change for dev/staging/prod)
- All endpoints defined in `lib/config/api_config.dart`

### Dependencies
- `flutter`, `google_fonts`, `smooth_page_indicator`
- `http` for API calls, `shared_preferences` for session
- `image` for compression, `intl` for date formatting

### Key Color Palette
- Primary: `#2A455A` (dark blue)
- Primary Dark: `#1F3344`
- Success: `#10B981` (green)
- Warning: `#F59E0B` (amber)
- Error: `#EF4444` (red)
- Pending: `#F97316` (orange)
- Background: `#FFFFFF` (white)
- Text Primary: `#1A1A2E`
- Text Secondary: `#6B7280`
- Text Hint: `#9CA3AF`

---