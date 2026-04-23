# E‑Voting System (Flutter + Firebase + Ethereum)

Monorepo containing:

- `evoting_app/` — Flutter mobile app (Android/iOS), mobile‑first UI
- `firebase/` — Firestore/Auth security rules + Cloud Functions API
- `blockchain/` — Solidity smart contracts + scripts (Hardhat)

## Prerequisites

- Flutter SDK
- Node.js 20+
- A Firebase project (Auth, Firestore, Cloud Messaging)
- (Optional) Ethereum RPC (testnet) for contract deployment

## Quick start

```bash
cd evoting_app
flutter pub get
flutter run
```

## End-to-end setup checklist

### 1) Firebase project

- Create a Firebase project
- Enable Authentication providers:
	- Email/Password
	- Phone
- Create Firestore database
- (Optional) Enable Cloud Messaging

### 2) Configure Flutter

Recommended:

```bash
cd evoting_app
dart pub global activate flutterfire_cli
flutterfire configure
```

### 3) Deploy Firestore rules/indexes + Functions

Install Firebase CLI if needed, then:

```bash
cd firebase
npm install

# required for anonymous vote key derivation
firebase functions:config:set app.voter_secret="REPLACE_WITH_LONG_RANDOM_SECRET"

# optional: chain config for anchoring
# firebase functions:config:set chain.rpc_url="https://..." chain.private_key="0x..." chain.contract_address="0x..."

firebase deploy --only firestore:rules,firestore:indexes,functions
```

### 4) Bootstrap first admin

Avoid manual Firestore edits by using the secret-protected bootstrap function:

```bash
# optional helper to generate a strong secret (PowerShell)
./firebase/scripts/generate-secrets.ps1

cd firebase
firebase functions:config:set app.bootstrap_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
firebase deploy --only functions
```

Then call the `bootstrapPromoteAdmin` function once with:

- `targetUid`: Firebase Auth UID to promote
- `bootstrapSecret`: value of `app.bootstrap_secret`

After bootstrapping the first admin, rotate/remove `app.bootstrap_secret` and redeploy Functions.

### 5) (Optional) Blockchain anchoring

```bash
cd blockchain
npm install
npm run compile
```

Deploy the contract (local hardhat or a testnet), then set the Functions chain config and redeploy functions.

## Notes

- Firebase Auth provides email/password and phone OTP login.
- Firestore stores elections/candidates/votes and supports real-time results.
- Cloud Functions performs privileged operations and blockchain anchoring.

## Production

See the operator checklist in [PRODUCTION_RUNBOOK.md](PRODUCTION_RUNBOOK.md).
