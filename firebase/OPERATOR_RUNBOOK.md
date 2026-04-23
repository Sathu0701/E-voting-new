# Operator runbook (Firebase + Flutter)

This is the minimal operational checklist to get the system running and verify it is working.

## 0) Preconditions

- Firebase project created
- Firestore enabled
- Auth enabled (Email/Password + Phone)
- (Optional) Cloud Messaging enabled
- Firebase CLI installed and logged in (`firebase login`)

## 1) Set required secrets

From `firebase/`:

```bash
firebase functions:config:set app.voter_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
```

Optional (only if you will anchor to chain):

```bash
firebase functions:config:set chain.rpc_url="https://..." chain.private_key="0x..." chain.contract_address="0x..."
```

Bootstrap secret (only for initial admin promotion; remove/rotate after use):

```bash
firebase functions:config:set app.bootstrap_secret="REPLACE_WITH_LONG_RANDOM_SECRET"
```

Tip: use `./scripts/generate-secrets.ps1` to generate a strong base64url secret.

## 2) Deploy backend

```bash
cd firebase
npm install
firebase deploy --only firestore:rules,firestore:indexes,functions
```

## 3) Bootstrap the first admin (CLI)

1) Create an account in the app (register + sign in).
2) Get the user UID (in Firebase Console → Authentication → Users).
3) Promote:

```bash
cd firebase
firebase functions:call bootstrapPromoteAdmin --data '{"targetUid":"REPLACE_UID","bootstrapSecret":"REPLACE_SECRET"}'
```

4) Remove/rotate bootstrap secret and redeploy Functions:

```bash
firebase functions:config:unset app.bootstrap_secret
firebase deploy --only functions
```

### If you cannot deploy Functions (Spark plan)

If your Firebase project is on the free **Spark** plan, Cloud Functions deployment may be blocked.
You can still bootstrap the first admin using the local operator script (Firebase Admin SDK), which writes `users/{uid}.role = "admin"`.

1) Register + sign in once in the app (this creates `users/{uid}` with role `voter`).
2) Promote by UID or email:

```bash
cd firebase
npm run promote-admin -- --uid "REPLACE_UID"
# or
npm run promote-admin -- --email "someone@example.com"
```

Then sign in via **Admin sign in** in the app.

If the admin email does not exist in Firebase Auth yet, you can also create + promote it in one step:

```bash
cd firebase
# Safest is to use PowerShell secure prompt and pipe to stdin (see below)
npm run bootstrap-admin -- --email "admin@gmail.com" --password-stdin
```

PowerShell example (no password in command history):

```powershell
cd firebase
$sec = Read-Host "Admin password" -AsSecureString
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
$plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)
$plain | npm run bootstrap-admin -- --email "admin@gmail.com" --password-stdin
$plain = $null
```

## 4) Create an election (in app)

- Sign in as admin
- Create election (draft)
- Add candidates
- Set election status to `active`

## 5) Verification checks

- Voter can see elections and candidates
- Voter can cast exactly one vote per election
- Voter cannot read raw votes (privacy)
- Admin can see real-time results
- Audit logs are being written on admin/vote actions

## 6) Rollback guidance

- Firestore rules/indexes: redeploy previous version from git
- Functions: `firebase deploy --only functions` with last-known-good code

## Notes for real elections

This project provides a secure *application-level* voting workflow, but real public elections typically require additional non-technical controls and independent security review (identity proofing, eligibility verification, audited deployment pipeline, incident response, recount procedures).