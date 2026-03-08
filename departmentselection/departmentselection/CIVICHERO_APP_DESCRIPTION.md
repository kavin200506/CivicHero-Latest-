# CivicHero – Full App Description (Start to Finish)

This document describes **every feature, screen, workflow, and detail** of the CivicHero Flutter mobile app, including small UI elements and configuration.

---

## 1. App Overview

- **Name:** CivicHero (project name: departmentselection)
- **Purpose:** Citizen-side civic issue reporting. Users report problems (potholes, streetlights, drainage, garbage, water leaks, road damage), attach a photo and location, and track status. The app uses AI for issue detection and supports voice commands.
- **Platform:** Flutter (Android primary; iOS setup present but not required for current development)
- **Backend:** Firebase (Auth, Firestore, Storage)

---

## 1.1 What We’ve Added (Recent Features)

- **Feature 7 – MLA & Ward Councillor Accountability Dashboard:** A sub-dashboard showing each political constituency’s unresolved hazard count and average resolution time, making road maintenance a publicly visible accountability metric for elected officials. Includes: ward-wise and MLA constituency-wise complaint summaries for Coimbatore (20 wards mapped to constituencies), unresolved count per ward/constituency, average resolution time per ward, worst-performing ward/constituency ranking, budget required per constituency (using repair cost data from Feature 2), issue-type breakdown per ward, performance grades (A–F), sortable by unresolved / avg time / budget / grade, constituency detail bottom sheet with ward breakdown, and a shareable report (copy to clipboard / share). Accessible from Home via the “MLA Accountability Report” card and route `/mla`.
- **Feature 6 – Gamification & Leaderboard:** Points and badges for reporting, verifying, and resolved issues; city leaderboard; profile stats; leaderboard teaser on Home.
- **Feature 5 – Contractor accountability & verification:** Verification workflow (pending → verified_fixed / reopened), verification screen, escalation of overdue complaints, accountability card on Home.
- **Feature 4 – Priority list & hotspot prediction:** AI-sorted priority list by severity and repair cost; hotspot prediction service (cluster-based risk zones using Firestore complaints + optional weather); map integration.
- **Feature 3 – Weather-aware severity:** OpenWeatherMap current weather and precipitation tiles; weather badge on Home; severity/repair-cost multipliers by rain and flood risk.
- **Feature 2 – AI severity & repair cost:** In-app severity scoring (confidence + issue type + description) and repair cost estimation (issue-type base costs × severity); displayed on capture form, status tracker, and priority list.
- **Feature 1 – Core reporting & AI issue detection:** Photo capture, YOLOv8-based 5-class detection (see Tech Stack below), Firestore issues, status tracking, map, directions, voice commands, Gemini chatbot, notifications.

---

## 2. Tech Stack & Configuration

### 2.1 Complete Tech Stack & Every API / Library

A full list of technologies used in CivicHero, including every external API, SDK, and service.

| Category | Technology | Purpose |
|----------|------------|--------|
| **Framework** | Flutter (SDK ≥3.0) | Cross-platform UI; Material 3 theme. |
| **Backend / DB** | Firebase Core, Cloud Firestore, Firebase Auth, Firebase Storage | Auth, real-time issues/users/notifications, image uploads. |
| **Location** | **Geolocator** | GPS: current position, distance between points (e.g. map radius, proximity alerts). |
| **Location** | **Geocoding** | Reverse geocoding: lat/lon → human-readable address (report form, status). |
| **Maps** | **Google Maps Flutter** | Map widget, markers, custom style (map_style.json), user and complaint markers. |
| **Maps** | **Google Maps Directions API** | Route polyline, distance and ETA for “Navigate” from map (GOOGLE_MAPS_API_KEY). |
| **Maps** | **flutter_polyline_points** | Decode Directions API polyline for drawing route on map. |
| **AI / Vision** | **YOLOv8 (Ultralytics) – IgniteX** | Object detection for civic issues. **Model:** Custom YOLOv8 trained with **10,000+ images** (train / validation / test split). **5 classes:** Pothole, Garbage Pile, Drainage Overflow, Streetlight Broken, Water Leak (Road Crack is manual only). **API:** Ultralytics predict API (`predict.ultralytics.com`); image uploaded to Firebase first, then URL sent for inference; 75% confidence threshold for suggestion. |
| **AI / Chat** | **Google Gemini API** | In-app Help chatbot (model: gemini-2.5-flash). Key: GEMINI_API_KEY / GOOGLE_GEMINI_API_KEY in .env. |
| **Voice** | **speech_to_text** | On-device speech recognition (e.g. en_IN) for voice commands on Capture and global voice. |
| **Voice** | **Google Cloud Speech-to-Text** | Optional enhanced speech (GOOGLE_SPEECH_API_KEY in .env). |
| **Voice** | **flutter_tts**, **audio_waveforms** | Text-to-speech and waveform UI for voice features. |
| **Weather** | **OpenWeatherMap API** | **Current weather:** `api.openweathermap.org/data/2.5/weather` (lat/lon, Coimbatore default). **Map tiles:** `tile.openweathermap.org/map/precipitation_new` for rain overlay on map. Key: OPENWEATHER_API_KEY. Used for weather badge, severity/repair-cost multipliers, and hotspot risk. |
| **Media / device** | **camera** | Capture issue photos (ResolutionPreset.medium). |
| **Media / device** | **permission_handler**, **path_provider** | Camera, location, microphone permissions; file paths. |
| **Network** | **http** | All REST calls: Ultralytics AI, Gemini, OpenWeatherMap, Google Directions, Firebase (if needed). |
| **Config** | **flutter_dotenv** | Load .env (API keys) at startup. |
| **Config** | **shared_preferences** | Voice settings, app preferences. |
| **Sharing** | **share_plus** | Share report / content (e.g. MLA dashboard report). |
| **In-app logic (no external API)** | **Severity scoring** | SeverityScoringService: combines AI confidence, issue type, description → severity score, level, urgency. |
| **In-app logic (no external API)** | **Repair cost** | RepairCostService: issue-type base costs × severity → estimated cost and range (Feature 2). |
| **In-app logic (no external API)** | **Hotspot prediction** | HotspotPredictionService: clusters Firestore complaints (lat/lon, severity, recency), optional weather multiplier; no external ML API. |

**Summary:** Geolocator + Geocoding for location and address; Google Maps SDK + Directions API + polyline for map and navigation; YOLOv8 (Ultralytics) model trained with 10,000+ images (train/validation/test) with 5 classes (Pothole, Garbage Pile, Drainage Overflow, Streetlight Broken, Water Leak); OpenWeatherMap for weather and precipitation tiles; Gemini for chatbot; Google Speech-to-Text (optional) for voice; Firebase for backend; http for all API calls; share_plus for sharing; and in-app severity, repair cost, and hotspot logic without extra APIs.

### 2.2 Dependencies (pubspec.yaml)

| Category | Packages |
|----------|----------|
| **Firebase** | firebase_core, cloud_firestore, firebase_auth, firebase_storage |
| **Maps & location** | google_maps_flutter, geolocator, geocoding, flutter_polyline_points |
| **Media & device** | camera, permission_handler, path_provider |
| **Network** | http |
| **Voice** | speech_to_text, flutter_tts, audio_waveforms |
| **Config** | flutter_dotenv, shared_preferences |
| **Sharing** | share_plus |

### 2.3 Environment (.env)

- **GOOGLE_SPEECH_API_KEY** – Google Cloud Speech-to-Text (optional; for enhanced voice).
- **GEMINI_API_KEY** – Gemini API for in-app Help chatbot.
- **GOOGLE_MAPS_API_KEY** – Maps SDK for Android + Directions API (map + route polyline).

Loaded at startup via `dotenv.load(fileName: ".env")`. If `.env` fails, app continues with a warning.

### 2.4 Theme & Constants (lib/utils/constants.dart)

- **AppColors:** primaryBlue `#2196F3`, primaryGreen `#4CAF50`, primaryOrange `#FF9800`, primaryRed `#F44336`, primaryPurple `#9C27B0`, lightGrey `#F5F5F5`, darkGrey `#616161`.
- **AppStrings:** appName `CivicHero`, labels for Home, History, Notifications, Profile, Capture, Upload.
- **DummyData:**  
  - **issueTypes:** Pothole, Streetlight Broken, Drainage Overflow, Garbage Pile, Water Leak, Road Crack.  
  - **departments:** Road Department, Electrical Department, Water & Sewerage, Sanitation Department, Public Works.  
  - **urgencyLevels:** Low, Medium, High, Critical.  
  - **statusSteps:** Reported, Assigned, In Progress, Resolved.

### 2.5 App entry (main.dart)

- **Splash/loading:** While auth is resolving, shows “Loading CivicHero...” with blue `CircularProgressIndicator`.
- **Theme:** Material 3, primary blue, white app bar with elevation 4.
- **Routes:** `/clear-data` (admin), `/capture`, `/history`, `/profile`, `/voice-help`, `/chatbot`, `/priority-list`, `/verify`, `/leaderboard`, `/mla` (MLA Accountability Dashboard).
- **Auth:** `StreamBuilder<User?>` on `FirebaseAuth.instance.authStateChanges()` → if logged in → `LoggedInWrapper`, else → `LoginScreen`.
- **Initialization order:** Widgets binding → load .env → Firebase.initializeApp() → VoiceControllerService.initialize() → runApp.

---

## 3. Authentication & Onboarding

### 3.1 Login (LoginScreen)

- **Fields:** Email, Password.
- **Actions:** Sign In, Forgot Password (sends reset email), “Create account” → RegisterScreen.
- **After login:** Requests camera & location via `PermissionHelper.requestPermissionsWithExplanation`; on success navigates to `LoggedInWrapper`. On permission denial, shows SnackBar but still allows access.
- **Errors:** Handles FirebaseAuthException (user-not-found, wrong-password, invalid-email, user-disabled, too-many-requests, network-request-failed) with user-friendly messages.

### 3.2 Register (RegisterScreen)

- **Fields:** Email, Password, Confirm Password.
- **Validation:** Passwords must match; Firebase creates user with email/password.
- **After register:** Same as login (permissions + LoggedInWrapper).

### 3.3 LoggedInWrapper

- **Role:** Decides first screen after login.
- **Logic:** Calls `ProfileService.isProfileComplete()`.  
  - If **incomplete** → `CompleteProfileScreen` (mandatory).  
  - If **complete** → `HomeScreen`.  
- **Loading:** Shows “Loading...” with `CircularProgressIndicator`.  
- **CompleteProfileScreen:** “Back” triggers sign-out and navigates to LoginScreen.

### 3.4 Complete Profile (CompleteProfileScreen)

- **Required fields:** Full Name, Email (read-only from auth), Phone, Address, Date of Birth, Gender (radio).
- **Address:** Can use `AddressAutocompleteField` (optional Google Places if PLACES_API_KEY in .env).
- **Mandatory mode:** When used from LoggedInWrapper, user cannot skip; on save → permissions request → `onProfileCompleted()` → wrapper shows HomeScreen.
- **Profile stored in:** Firestore `users/{uid}` (fullName, email, phonenumber, role/department, address, dob, gender).

---

## 4. Main Navigation (Bottom Bar)

- **Widget:** `CustomBottomNavigation(currentIndex)` with 5 items.
- **Styling:** White background, light grey shadow, selected = primaryBlue, unselected = darkGrey, fixed type.
- **Tabs:**
  1. **Home** – `Icons.home_outlined` / `Icons.home`, label “Home”.
  2. **History** – `Icons.history_outlined` / `Icons.history`, label “History”.
  3. **Capture** – Center FAB-style: blue circle with `Icons.camera_alt`, label “Capture”.
  4. **Map** – `Icons.map_outlined` / `Icons.map`, label “Map”.
  5. **Profile** – `Icons.person_outline` / `Icons.person`, label “Profile”.
- **Behavior:** `onTap` → `Navigator.pushReplacement` to the corresponding screen (no persistent tab state; each tap replaces current route).
- **Note:** Notifications (Alerts) tab was replaced by Map; NotificationsScreen exists in code but is not in the bottom bar (can be reached by route or future UI).

---

## 5. Home Screen

- **App bar:** “CivicHero” with `Icons.location_city`, Chat bubble (Help & FAQ → ChatbotScreen), Logout (sign out and clear stack to LoginScreen).
- **Body:** If not logged in, shows “You must be logged in…”. If logged in, `StreamBuilder` on `ReportService.getUserComplaintsStream(user.uid)`.
- **Status change detection:** Compares current Firestore status with `_lastStatuses`; on change to Assigned / In Progress / Resolved: creates a notification via `NotificationService.createStatusChangeNotification` and shows a SnackBar.
- **Stats:** “Active Complaints” (status != Resolved), “Resolved This Week” (Resolved + reported in last 7 days); shown in two stat cards (primaryOrange, primaryGreen).
- **Welcome card:** Gradient blue card with user email, “Welcome to CivicHero!”, short subtitle, and “Report New Issue” button → CaptureScreen.
- **Recent Activity:** Up to 3 most recent complaints; each card shows issue type, department, status badge, tap → StatusTrackerScreen(complainId).
- **Bottom bar:** `CustomBottomNavigation(currentIndex: 0)`.
- **Floating:** `GlobalVoiceButton` for global voice commands (e.g. open camera, show reports, profile, refresh).

---

## 6. Report / Capture Flow (CaptureScreen)

### 6.1 Permissions & camera

- **On init:** `PermissionHelper.arePermissionsGranted()`; if not, `requestPermissionsWithExplanation` (camera, location; optional microphone for voice).
- **Camera:** `availableCameras()` → first camera, `ResolutionPreset.medium`, no audio. Preview in a rounded `ClipRRect` with fade-in.

### 6.2 Two phases

- **Phase 1 – Camera UI:**  
  - Full-screen preview.  
  - **Capture button:** Large circular button (AI/camera icon); on tap captures photo → stores in `_capturedImage` (XFile).  
  - **Voice input:** `VoiceInputButton` at bottom-right (camera UI) and again in form UI; uses `speech_to_text` (or Google Speech if configured); sends transcript + confidence to `_handleVoiceCommand` for issue type, urgency, take photo, retake, confirm, submit, cancel, etc.  
  - **App bar:** “Capture Issue”, “Voice Commands Help” (?) → VoiceCommandHelpScreen, back/discard.  
- **Phase 2 – Report form (after photo taken):**  
  - Shows captured image, location section, issue type dropdown, department dropdown, urgency dropdown, description field, same VoiceInputButton, Submit button.  
  - **No** floating GlobalVoiceButton on this screen (removed to avoid overlap with mic).

### 6.3 Location

- Fetched via `ReportService.getCurrentLocation()` (Geolocator + geocoding → address string). Shows address or “Fetching…” or error. “Refresh” re-fetches.

### 6.4 AI issue detection (optional)

- **Service:** `UltralyticsAIService` (IgniteX): image uploaded to Firebase first, then image URL sent to external API.  
- **Model:** 5 classes – drainage, garbage, pothole, streetlight, waterleak (Road Crack not in model; user can select manually).  
- **Result:** Suggests issue type and department; user can change. Confidence threshold 75%.  
- **UI:** “Analyzing with AI” card; then “AI Result” card with suggestion or error.

### 6.5 Submit

- **Flow:** Report data (issue type, department, urgency, description, image file) → `ReportService.submitReport()`.  
- **submitReport:** Generates `complainId` (CH + timestamp), gets current location, uploads photo to Storage `issues/{uid}/{uid}_{complainId}.jpg`, fetches reporter name/phone from ProfileService, creates Complaint, saves to Firestore `issues/{complainId}` with status `"Reported"`.  
- **After submit:** Success dialog “Report Submitted” → pop to root. On error, message shown on screen.

### 6.6 Voice commands on Capture

- **VoiceInputButton:** Mic button with pulse/scale animation; tap to start/stop listening; transcript and confidence passed to `VoiceCommandProcessor.processCommand()` and then to `_handleVoiceCommand` (select issue type, set urgency, take photo, retake, confirm photo, submit, cancel, show help).  
- **Global voice:** CaptureScreen does **not** show GlobalVoiceButton; only the in-screen mic is used.

### 6.7 Confirm report (ConfirmReportScreen)

- Used when a separate confirmation step is needed: shows image, issue type, department, urgency, description, address; Edit and Submit. Submit calls `ReportService.submitReport()` with the same data and image file.

---

## 7. Complaint Data Model & Firestore

### 7.1 Complaint (lib/models/complaint.dart)

- **complainId** – Unique (e.g. CH + timestamp).  
- **issueType** – e.g. Pothole, Streetlight Broken, Drainage Overflow, Garbage Pile, Water Leak, Road Crack.  
- **department** – Road Department, Electrical Department, etc.  
- **urgency** – Low, Medium, High, Critical.  
- **latitude, longitude** – double.  
- **address** – Human-readable.  
- **description** – User text.  
- **status** – Reported, Assigned, In Progress, Resolved.  
- **reportedDate** – DateTime.  
- **imageUrl** – Firebase Storage URL.  
- **userId** – Reporter’s Firebase UID.  
- **reporterName, reporterPhone** – From profile.

### 7.2 Firestore

- **Collection `issues`:** One document per complaint; ID = complainId. Fields stored in snake_case (e.g. `complain_id`, `issue_type`, `reported_date`, `user_id`).  
- **Collection `users`:** Profile per uid (fullName, email, phonenumber, role, address, dob, gender).  
- **Collection `notifications`:** Per-user notifications (userId, title, message, type, timestamp, isRead, complainId).

---

## 8. History Screen

- **Stream:** `ReportService.getUserComplaintsStream(user.uid)` (issues where `user_id == uid`, ordered by `reported_date` desc).  
- **Filter chips:** All, Resolved, In Progress, Assigned, Reported (or similar). `_selectedFilter` filters the list.  
- **Stats row:** Total, Resolved count, Pending count (three small stat cards).  
- **List:** Each complaint card; tap → StatusTrackerScreen(complainId).  
- **Empty state:** Animated inbox icon + “No {filter} complaints found” + subtitle.  
- **Bottom bar:** currentIndex: 1. **Floating:** GlobalVoiceButton.  
- **Voice:** Filter reports (e.g. “show resolved”), scroll down, refresh.

---

## 9. Status Tracker Screen

- **Input:** `complainId`.  
- **Stream:** Firestore `issues/{complainId}.snapshots()` for real-time updates.  
- **UI:**  
  - Green gradient card with status icon (AnimatedSwitcher), progress bar (TweenAnimationBuilder), “Complaint Resolved!” or “Complaint Submitted Successfully!”.  
  - **StatusTimeline** – Steps: Reported → Assigned → In Progress → Resolved; current step highlighted.  
  - Complaint details (issue type, department, address, description, image, reporter, etc.).  
- **App bar:** Share button (share dialog).  
- **Bottom bar:** Shown with correct index when applicable.

---

## 10. Map Screen

### 10.1 Purpose

- Show **all non-resolved issues** (from Firestore `issues`, status != Resolved) on a map; filter by type, urgency, and radius; show user location; navigate to a complaint and get directions.

### 10.2 Data

- **Stream:** `issues` collection, orderBy `reported_date` desc, limit 200; in code filter `status != 'Resolved'`.  
- **Complaint position:** `latitude`, `longitude` (no nested `location.lat`/`location.lon`).  
- **Filtering:** By `issueType`, `urgency`, and haversine distance from current location (radius 1–50 km). Filter state: `_selectedIssueType`, `_selectedUrgency`, `_radiusKm`.

### 10.3 Map UI

- **Google Map:** Initial position Coimbatore (11.0168, 76.9558); custom style from `assets/map_style.json` (muted: POI/transit off, light roads/water/landscape).  
- **myLocationEnabled:** false (custom user marker used).  
- **Markers:** One marker per filtered complaint (urgency-colored icon from `marker_builder.dart`; “my” reports get a star badge). User marker: custom pulsing arrow from `user_marker_builder.dart` (bearing, pulse animation), zIndex 999.  
- **Polylines:** When user taps “Navigate” on a complaint card, Directions API is called and a blue polyline is drawn; route info banner shows distance + ETA; “Clear route” removes it.  
- **Floating UI:**  
  - Header card: “Nearby Issues”, radius pill (e.g. “5 km”), filter icon (opens filter bottom sheet).  
  - “X active issues nearby” badge.  
  - FABs: My Location (center on user), Refresh (re-apply filters), Report (navigate to CaptureScreen).  
  - Legend (collapsible): Low/Medium/High/Critical colors + “My Report”.  
- **Complaint card (bottom):** When a marker is tapped, slide-up card with image/placeholder, issue type, address, status badge, urgency chip, “X km away”, “View Details” (→ StatusTrackerScreen), “Navigate” (draw route), clear route button.  
- **Proximity alerts:** When user is within 200 m of any non-resolved complaint (by `Geolocator.distanceBetween`), show a dialog once per complaint (tracked in `_alertedComplaintIds`). Dialog: urgency-colored header, “Nearby Issue Alert”, issue type, status, urgency, address, safety tip by issue type, Dismiss / View on Map. HapticFeedback on show. Resolved complaints are removed from alerted set when data refreshes.

### 10.4 Helpers

- **map_utils.dart:** `haversineDistanceKm()` for radius filter and “X km away”.  
- **directions_service.dart:** `getDirections(origin, destination, apiKey)` → polyline points, distance text, duration text (Directions API + flutter_polyline_points).  
- **marker_builder.dart:** `urgencyColor()`, `buildUrgencyMarkerIcon()`, `buildClusterIcon()` (cluster icon not used after removing cluster package; single markers only).  
- **user_marker_builder.dart:** `buildUserLocationIcon(bearing, pulseOpacity)` for the custom user location marker.

### 10.5 State

- **Pulse:** `AnimationController` (2 s, repeat reverse) drives outer ring opacity (0.15–0.35) for user marker.  
- **Tab:** Uses `AutomaticKeepAliveClientMixin` so map state is kept when switching tabs.

---

## 11. Profile Screen

- **Data:** `ProfileService.fetchProfile()`.  
- **Displays:** Full name, email, phone, address, DOB, gender.  
- **Edit:** Navigate to EditProfileScreen; save via `ProfileService.upsertProfile()`.  
- **Other:** Voice settings (language, etc. via VoiceSettingsWidget), logout.  
- **Bottom bar:** currentIndex: 4. **Floating:** GlobalVoiceButton.

---

## 12. Notifications Screen

- **Stream:** `NotificationService.getUserNotificationsStream(userId)` (notifications where `userId == uid`, orderBy timestamp desc).  
- **Actions:** Mark all as read, Clear all (with confirmation).  
- **List:** Each notification (title, message, type, time); tap can open related complaint (StatusTrackerScreen).  
- **Not in bottom nav:** Replaced by Map; screen still exists and can be opened by route or future entry point.

---

## 13. Voice System

### 13.1 GlobalVoiceButton

- Floating button on Home, History, Profile (and previously Alerts); **not** on CaptureScreen.  
- Listens for global commands and dispatches via `VoiceCommandEvent` (navigate to camera, reports, profile, refresh, etc.).

### 13.2 VoiceInputButton (mic)

- Used on CaptureScreen (camera and form).  
- **speech_to_text** (or Google Speech if configured); language e.g. `en_IN`.  
- Visual: pulse/scale animation while listening; sends transcript + confidence to callback.  
- Processes commands: issue type, urgency, take photo, retake, confirm, submit, cancel, help.

### 13.3 VoiceCommandProcessor & VoiceCommandEvent

- **VoiceCommandProcessor:** Parses transcript → `VoiceCommand` (type + optional data). Types: openCamera, viewHistory, selectIssueType, setUrgency, submitReport, cancel, showHelp, unknown.  
- **VoiceCommandEvent:** Global listener; screens (Home, Capture, History, etc.) subscribe and react (e.g. navigate, set dropdown, submit).

### 13.4 Voice Command Help (VoiceCommandHelpScreen)

- Lists all commands by category (navigation, issues, urgency, camera, actions, reports, profile).  
- Supports English, Tamil, Hindi (language selector).  
- Access: from CaptureScreen app bar “Voice Commands Help”, or via voice “show help”.

### 13.5 Voice Controller Service

- Initialized in main. Manages speech recognition and TTS; used by VoiceInputButton and global voice.  
- **VoiceSettingsService / VoiceSettingsWidget:** Language and other voice preferences (e.g. stored in SharedPreferences).

---

## 14. Help & Chatbot

- **Entry:** Home app bar → Chat bubble → ChatbotScreen.  
- **GeminiChatService:** Sends user message to Gemini API (model gemini-2.5-flash) with system instruction describing CivicHero (report issues, photo, location, history, status, notifications).  
- **UI:** Chat list; user messages and bot replies; input field; “Chat is disabled” if GEMINI_API_KEY missing.  
- **API key:** From .env `GEMINI_API_KEY` or `GOOGLE_GEMINI_API_KEY`.

---

## 15. Notifications (Backend)

- **NotificationService:**  
  - Create notification (userId, title, message, type, complainId).  
  - Stream: `getUserNotificationsStream(userId)`.  
  - Mark as read (one or all), delete one or all.  
  - **createStatusChangeNotification:** Called from HomeScreen when status changes to Assigned / In Progress / Resolved; creates a notification with friendly title/message/type.

### NotificationModel

- id, title, message, type, timestamp, isRead, complainId, userId.

---

## 16. Permissions

- **PermissionHelper:**  
  - Camera, location (and optionally microphone).  
  - `arePermissionsGranted()`, `requestPermissionsWithExplanation(context)` – shows dialog explaining why (camera for issues, location for tagging).  
  - If denied, SnackBar or dialog with “Open Settings” (e.g. `Geolocator.openAppSettings()`).  
- **Android:** AndroidManifest has camera, fine/coarse location, storage, record_audio, internet.  
- **iOS:** Info.plist usage descriptions for camera, location (when in use + always), microphone.

---

## 17. Admin / Dev

- **Route `/clear-data`:** AdminClearDataScreen – clear Firestore collections (e.g. issues, users, notifications) for testing.  
- **clear_firebase_data.dart:** Utility to clear named collections.  
- **firebase_helper.dart:** Diagnostic helper for Firebase connectivity.

---

## 18. Small UI/UX Details

- **Bottom nav:** Capture tab is a filled blue circle (not outline icon).  
- **Status badges:** Color by status (e.g. Reported = blue, Assigned = orange, In Progress = purple, Resolved = green).  
- **Urgency chips:** Color by urgency (Low green, Medium orange, High red, Critical dark red).  
- **Cards:** Rounded corners (8–24 px), light shadows, gradient or solid fills.  
- **Loading:** CircularProgressIndicator (often primaryBlue) and short text (“Loading…”, “Loading CivicHero...”).  
- **Empty states:** Icon (e.g. inbox) + message + optional subtitle.  
- **SnackBars:** For success (e.g. green), errors (red), info (default).  
- **Map:** Complaint card handle bar (small grey rounded bar at top); distance in km; “View Details” and “Navigate” buttons.  
- **App bar:** Consistent blue background, white icons/text, elevation 4.

---

## 19. Workflow Summary

1. **First launch:** Login or Register → (if new) Complete Profile → Home.  
2. **Report issue:** Home “Report New Issue” or Capture tab → take photo → (optional) AI analysis → fill/voice form → Submit → success dialog → back to root.  
3. **Track:** Home/History → tap complaint → Status Tracker (live Firestore).  
4. **Map:** Map tab → see issues and user location → filter/radius → tap marker → card → View Details or Navigate (polyline + ETA). Proximity alerts when within 200 m.  
5. **Notifications:** Created when status changes; read/cleared in NotificationsScreen (when opened via route).  
6. **Help:** Home → Chat → Gemini chatbot; Capture → Voice Commands Help.  
7. **Profile:** Profile tab → view/edit profile, voice settings, logout.  
8. **MLA Accountability:** Home → “MLA Accountability Report” card → dashboard (By Constituency / By Ward), sort by unresolved/time/budget/grade, tap constituency for ward breakdown, Share report (copy/share).

---

## 20. File/Asset Summary

- **Assets:** `.env`, `assets/map_style.json`.  
- **Icons:** `assets/icon/app_logo.png` (launcher).  
- **Key screens:** main, logged_in_wrapper, login, register, complete_profile, home, capture, confirm_report, history, status_tracker, map_screen, profile, edit_profile, notifications, chatbot, voice_command_help, admin_clear_data, priority_list_screen, verification_screen, leaderboard_screen, **mla_dashboard_screen**, (issue_detection, urgency_selection, location_screen as needed in flow).  
- **Services:** report_service, notification_service, profile_service, ultralytics_ai_service, gemini_chat_service, voice_controller_service, google_speech_service, voice_settings_service, repair_cost_service, severity_scoring_service, weather_service, hotspot_prediction_service, accountability_service, gamification_service, **accountability_analytics_service**.  
- **Models:** complaint, profile, notification_model, voice_command, voice_command_event, department, user_stats, **ward_stats**.  
- **Utils:** coimbatore_wards (ward/constituency data and nearest-ward lookup for MLA dashboard).  
- **Widgets:** bottom_navigation, global_voice_button, voice_input_button, voice_settings_widget, address_autocomplete_field, status_timeline, language_selector.

---

## 21. MLA & Ward Councillor Accountability Dashboard (Feature 7)

- **Entry:** Home screen → “MLA Accountability Report” card (gradient blue); route `/mla` → MLADashboardScreen.
- **Data source:** Firestore `issues` (orderBy reported_date desc, limit 1000). Complaints are assigned to wards by **GPS proximity** via `CoimbatoreWards.findNearestWard(lat, lon)` (lib/utils/coimbatore_wards.dart): 20 Coimbatore wards with center coordinates and constituency/MLA names; nearest ward within ~3 km only.
- **Analytics:** AccountabilityAnalyticsService: per-ward stats (total, unresolved, resolved, critical, overdue >7 days, avg resolution hours, total budget required from Feature 2 repair cost, issue-type breakdown, avg severity, performance grade A–F); aggregated to constituency stats; constituencies ranked by unresolved count (worst first).
- **UI:** SliverAppBar with “MLA Accountability” / “Coimbatore — Public Road Maintenance Report”, city-wide summary pills (total / unresolved / resolved), TabBar: “By Constituency” and “By Ward”. Sort bar: Unresolved, Avg Time, Budget, Grade. Constituency cards: grade circle, MLA name, rank badge, stats row, budget row, critical banner; tap → DraggableScrollableSheet with resolution rate bar, issue breakdown (aggregated from wards), and ward mini-rows. Ward tab: list of WardStats with grade, unresolved, avg time, overdue. Share FAB: builds text report and copies to clipboard (share_plus available for native share).
- **Models:** WardStats, ConstituencyStats, PerformanceGrade (lib/models/ward_stats.dart). No new Firestore collections; all computed at report generation time.

This is the full description of the CivicHero app from start to end, including every major feature and small detail covered by the codebase.
