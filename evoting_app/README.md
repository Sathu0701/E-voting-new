# Flutter app (E‑Voting)

## Features implemented

- Firebase Auth sign-in (email/password + phone OTP)
- Registration (email/password) + user doc provisioning
- Role-based dashboard (admin tile appears for `role=admin`)
- Elections list + election detail + voting confirmation
- One-person-one-vote enforcement via server transaction (vote request queue)
- Live results (streams) + bar chart breakdown + turnout (unique voters)
- Admin panel: create elections, add candidates, start/end election
- Admin action: anchor pending votes on-chain (requires chain config)
- Offline banner + FCM token registration (best-effort)

## Setup

1) Create a Firebase project and add Android/iOS apps.
2) Configure Firebase for Flutter.

Recommended (FlutterFire CLI):

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

This generates `lib/firebase_options.dart`. Then update app initialization to use it if desired.

3) Run:

```bash
flutter pub get
flutter run
```

## Admin bootstrap

For the first admin, set `users/{uid}.role = 'admin'` in Firestore (operator step).


## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
