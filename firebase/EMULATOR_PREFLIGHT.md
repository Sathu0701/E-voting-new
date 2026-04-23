# Emulator preflight (recommended before production deploy)

This repository currently includes Rules + Functions. You can use Firebase Emulators to validate:

- Rules deny direct writes to votes
- Request-queue docs can be created by authenticated users
- Functions triggers process requests and write back `requestStatus`

## Setup

```bash
cd firebase
npm install
npm --prefix functions install
```

## Start emulators

If you have `firebase-tools` installed:

```bash
cd firebase
firebase emulators:start --only firestore,functions
```

## Manual preflight checklist

1) Sign in via the app configured to emulator (optional) or use a small script/tool to write to emulator Firestore.
2) Create `voteRequests/{id}` with electionId + candidateId; confirm trigger updates it to `requestStatus=success`.
3) Confirm a second vote for the same election returns `duplicate_vote` (or `failed`) via `requestStatus`.
4) Confirm reading `elections/{id}/votes/*` is denied for voter role.

## Notes

This preflight is intentionally manual and minimal. For real elections, add a dedicated automated integration test harness and run it in CI against emulators.