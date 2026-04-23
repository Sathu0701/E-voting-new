# Firebase backend

This folder contains Firestore rules/indexes and Cloud Functions.

Operator guide: see `OPERATOR_RUNBOOK.md`.

## What’s included

- Firestore rules: `firestore.rules`
- Indexes: `firestore.indexes.json`
- Functions: `functions/index.js`

## Required Firebase project setup

1) Create a Firebase project
2) Enable:
- Authentication: Email/Password, Phone
- Firestore
- Cloud Messaging

## Configure Functions secrets

These are required for anonymous voting key derivation and (optional) blockchain anchoring.

```bash
cd firebase
# voter marker secret
firebase functions:config:set app.voter_secret="REPLACE_WITH_RANDOM_SECRET"

# chain config (only if anchoring on-chain)
firebase functions:config:set chain.rpc_url="https://..." \
  chain.private_key="0x..." \
  chain.contract_address="0x..."
```

## Deploy

```bash
cd firebase
firebase deploy --only firestore:rules,firestore:indexes,functions
```

## Bootstrap the first admin (recommended)

The backend includes a one-time bootstrap function so you don’t need to manually edit Firestore for the very first admin:

1) Set the bootstrap secret and deploy functions:

```bash
cd firebase
firebase functions:config:set app.bootstrap_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
firebase deploy --only functions
```

2) Call the callable function `bootstrapPromoteAdmin` with:

- `targetUid`: UID to promote
- `bootstrapSecret`: must match `app.bootstrap_secret`

If you already have the Flutter app set up with the Functions SDK, call it from a trusted admin-only screen/tool.

If you don’t, you can invoke it via the Firebase CLI (uses your Firebase credentials):

```bash
cd firebase
firebase functions:call bootstrapPromoteAdmin --data '{"targetUid":"REPLACE_UID","bootstrapSecret":"REPLACE_SECRET"}'
```

After the first admin is promoted, rotate/remove `app.bootstrap_secret` and redeploy Functions.

## Data model (high level)

- `users/{uid}`: { role: 'admin'|'voter', ... }
- `elections/{electionId}`: { name, status, startsAt, endsAt, ... }
- `elections/{electionId}/candidates/{candidateId}`: { displayName, party }
- `elections/{electionId}/votes/{voteId}`: { candidateId, commitment, anchor{...} }
- `elections/{electionId}/results/aggregate`: { totalVotes, uniqueVoters, perCandidate{...} }
- `auditLogs/{id}`: server-only audit trail

## Request queues

Because some client environments may not have a stable callable Functions SDK, the app can enqueue requests:

- `voteRequests`: voter casts a vote (server validates + writes vote + updates aggregates)
- `adminRequests`: admin creates elections/candidates and sets election status
- `anchorRequests`: admin anchors pending votes on-chain
