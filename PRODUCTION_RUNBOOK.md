# Production runbook (E‑Voting)

This is an operator-focused checklist to deploy and verify the system.

## Assumptions

- Firebase project is already created and Flutter is already connected via `flutterfire configure`.
- You have Firebase CLI installed and authenticated.
- For `firebase/functions`, use Node.js 20.x locally (matches `functions/package.json` engines).
- Blaze (pay-as-you-go) is only required if you deploy Cloud Functions.

## 1) Set required secrets

The backend requires `app.voter_secret` to derive a per-election voter marker (one-person-one-vote without storing UID in votes).

Generate secrets:

- PowerShell: `./firebase/scripts/generate-secrets.ps1`

Set secrets:

```bash
cd firebase
firebase functions:config:set app.voter_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
```

Optional (only if using blockchain anchoring):

```bash
firebase functions:config:set chain.rpc_url="https://..." chain.private_key="0x..." chain.contract_address="0x..."
```

Optional (bootstrap first admin, then remove/rotate):

```bash
firebase functions:config:set app.bootstrap_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
```

## 2) Deploy backend

### Option A: No Blaze (Spark-compatible, no Functions)

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes
```

### Option B: Blaze (with Functions)

```bash
cd firebase
npm install
firebase deploy --only firestore:rules,firestore:indexes,functions
```

Notes:

- If Blaze is not enabled, `functions` deployment will fail before upload.
- Firestore deploy may prompt to delete indexes that exist in the project but are missing from `firestore.indexes.json`. Keep the file in sync with desired production indexes before confirming deletion.

## 3) Bootstrap the first admin

### No Blaze (recommended if Functions are not deployed)

Promote an existing user to admin using the local operator script:

```bash
node firebase/scripts/promote-admin.js --email REPLACE_ADMIN_EMAIL
```

Or bootstrap/create an admin account directly:

```bash
node firebase/scripts/bootstrap-admin.js --email REPLACE_ADMIN_EMAIL --password-stdin
```

### Blaze + Functions path (optional)

If you set `app.bootstrap_secret`, promote a UID to admin:

```bash
cd firebase
firebase functions:call bootstrapPromoteAdmin --data '{"targetUid":"REPLACE_UID","bootstrapSecret":"REPLACE_SECRET"}'
```

After this succeeds:

- Remove/rotate `app.bootstrap_secret`
- Redeploy Functions

## 4) Verify core flows (manual)

Voter:

- Register (email/password)
- Login (email/password or phone OTP)
- Open an active election
- Cast a vote
- Verify receipt shows processed

Admin:

- Create an election (draft)
- Add candidates
- Set election status to `active`
- Verify results update in real time

## 5) Preflight (recommended)

Run the local preflight script to validate tooling + show what to check before going live:

- `./firebase/scripts/preflight.ps1`

## Login troubleshooting (common issues)

If users cannot log in, these are the most common root causes:

- Firebase Auth providers not enabled:
	- Enable **Email/Password** (for email login/registration).
	- Enable **Phone** (for OTP flows).
- Phone OTP prerequisites:
	- If you see billing / quota errors, either:
		- Upgrade the Firebase project to **Blaze**, or
		- Use **Authentication → Sign-in method → Phone → Test phone numbers** for controlled testing.
	- Spark-safe OTP test flow:
		- In Firebase Console, open **Authentication → Sign-in method → Phone → Test phone numbers**.
		- Add a test number (example: `+919000000001`) and a fixed 6-digit code (example: `123456`).
		- In the app, enter that same test number and use the fixed code when prompted.
		- Do not expect real SMS delivery for normal phone numbers on Spark.
	- Android OTP may require correct app setup in Firebase (package name, SHA-1/SHA-256) for Play Integrity/SafetyNet.
	- iOS OTP requires APNs setup for your bundle ID.
- Platform config mismatch:
	- Android uses `evoting_app/android/app/google-services.json`.
	- Web/iOS/desktop require valid `evoting_app/lib/firebase_options.dart` (run `flutterfire configure`).
- Firestore rules not deployed:
	- Login can succeed but the app may show `permission-denied` if it cannot read/write `users/{uid}`.
	- Deploy rules/indexes as in step (2).
- Admin login specifics:
	- Admin login requires `users/{uid}.role == "admin"`.
	- Without Functions, use `firebase/scripts/promote-admin.js` or `firebase/scripts/bootstrap-admin.js`.
	- If you used `bootstrapPromoteAdmin`, remove/rotate `app.bootstrap_secret` and redeploy Functions.

## Rollback notes

- Firestore rules + Functions deployments are versioned by Firebase; if a deploy breaks, redeploy the last known-good revision.
- Do not rotate `app.voter_secret` mid-election unless you also accept resetting voter markers (it will affect duplicate-prevention).
