# PulseFit

PulseFit is a Flutter fitness app focused on workout execution, routine planning, scheduling, progress tracking, and health-data integration.

It combines local-first performance (Hive), cloud sync (Firebase), guided onboarding, and a production-style session flow.

## Features

- Auth and account flow with Firebase Authentication (email + Google sign-in support in dependencies).
- Workout Hub: exercise discovery, category browsing, equipment/category filters, routine creation/editing, and plan scheduling.
- Active workout session: set/rep logging, rest timers, exercise GIF previews, and finish workflow with summary.
- Health integration (`health` package): reads activity metrics (e.g., steps and active calories) when enabled.
- In-app notifications center and scheduled local notifications.
- Dashboard and analytics views (charts + calendar-based activity tracking).
- Onboarding + interactive in-app feature tour.
- Offline-friendly storage with optional cloud sync behavior.

## Screenshots

<p align="center">
  <img src="assets/screenshots/home.png" alt="Home screen" width="260"/>
  <br/>
  <em>Home (Light Theme): Dashboard overview with quick access to workout flow.</em>
</p>

<p align="center">
  <img src="assets/screenshots/workout-hub.png" alt="Workout Hub screen" width="260"/>
  <br/>
  <em>Workout Hub (Light Theme): Browse routines and start training sessions.</em>
</p>

<p align="center">
  <img src="assets/screenshots/active-session.png" alt="Active Session screen" width="260"/>
  <br/>
  <em>Active Session (Light Theme): Track sets, reps, and rest in real time.</em>
</p>

<p align="center">
  <img src="assets/screenshots/reminder.png" alt="Reminder screen" width="260"/>
  <br/>
  <em>Reminder (Light Theme): PulseFit workout notification and reminder flow.</em>
</p>

<p align="center">
  <img src="assets/screenshots/profile.png" alt="Profile screen" width="260"/>
  <br/>
  <em>Profile (Dark Theme): Personal settings and account configuration.</em>
</p>

<p align="center">
  <img src="assets/screenshots/routine.png" alt="Routine creation screen" width="260"/>
  <br/>
  <em>Routine Creation (Light Theme): Build and customize workout routines.</em>
</p>

<p align="center">
  <img src="assets/screenshots/activity.png" alt="Activity screen" width="260"/>
  <br/>
  <em>Activity (Dark Theme): Review completed sessions and recent training activity.</em>
</p>

## Tech Stack

- Flutter (Dart 3)
- State management: `provider`
- Routing: `go_router`
- Local storage: `hive`, `hive_flutter`
- Backend: `firebase_core`, `firebase_auth`, `cloud_firestore`
- Notifications: `flutter_local_notifications`, `timezone`, `flutter_timezone`
- Health APIs: `health`
- Media/network: `cached_network_image`, `http`
- UI/animation: `fl_chart`, `table_calendar`, `lottie`, `google_fonts`

## Project Structure

```text
lib/
  core/         # routing, theme, navigation, onboarding targets
  data/         # repositories, models, API/firestore services
  models/       # runtime workout/session models
  pages/        # feature pages and user flows
  screens/      # screen-level UI modules
  services/     # notifications, sync, hive bootstrap
  widgets/      # shared UI components
  tools/        # utility/seed tooling
```

## Getting Started

### 1. Prerequisites

- Flutter SDK installed (`flutter doctor` should pass for Android).
- Android Studio + Android SDK (for Android builds).
- Firebase project configured for Android.

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Configure Environment Variables

Create a `.env` file in project root (this repo loads `.env` at app startup):

```env
RAPIDAPI_KEY=your_rapidapi_key
RAPIDAPI_HOST=exercisedb.p.rapidapi.com
EXERCISEDB_BASE_URL=https://exercisedb.p.rapidapi.com

# Optional tooling keys (used by seed tools if needed)
SEED_EMAIL=
SEED_PASSWORD=
```

### 4. Firebase Setup (Android)

- Place `google-services.json` at `android/app/google-services.json`.
- Ensure Firebase services are enabled in your project (Auth/Firestore as required).

### 5. Run the App

```bash
flutter run
```

## Build

### Android APK (debug/release)

```bash
flutter build apk
```

### Android App Bundle (Play Store)

```bash
flutter build appbundle
```

## Try The App

- Download the latest Android APK from the repository Releases page.
- Install it on your Android device and allow notification permissions for the full reminder experience.
- If you only want a quick preview, use the Appetize demo link (when runtime quota is available).

## Open Source Support

- If this project helped you, please star the repository.
- Fork the project to build your own version.
- Create a feature branch, make your changes, and open a Pull Request.
- Issues and feature requests are welcome in the Issues tab.

## iOS Note

The codebase is cross-platform Flutter, but iOS build/sign/archive steps require macOS + Xcode.
You can develop on Windows, then finalize iOS on a Mac (local or cloud Mac CI).

## Configuration Notes

- Notification small icon: `@drawable/ic_stat_notification`.
- Router entry point: `lib/core/router/app_router.dart`.
- App startup/bootstrap: `lib/main.dart`.

## Quality Checks

```bash
flutter analyze
flutter test
```

## Security and Secrets

- Do not commit real API keys or private credentials.
- Keep `.env` local and provide `.env.example` for team onboarding.
- Use Firebase security rules appropriate for production before release.

## Troubleshooting

- If exercise GIFs fail to show: verify `RAPIDAPI_KEY` / `RAPIDAPI_HOST` and confirm exercise catalog data is available.
- If notifications do not appear: check Android notification permission/channel settings and `NotificationService` initialization in `main.dart`.
- If login/sync fails: verify Firebase configuration and `google-services.json`.

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

