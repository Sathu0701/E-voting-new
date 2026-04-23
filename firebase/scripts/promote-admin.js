#!/usr/bin/env node

/**
 * Promote a Firebase Auth user to admin by writing `users/{uid}.role = "admin"`.
 *
 * Why: Admin access in the Flutter app is controlled by Firestore rules + `users/{uid}.role`.
 * This script lets an operator bootstrap admins WITHOUT Cloud Functions.
 *
 * Usage (run from repo root or firebase/):
 *   node firebase/scripts/promote-admin.js --email someone@example.com
 *   node firebase/scripts/promote-admin.js --uid <UID>
 *
 * Optional:
 *   --serviceAccount <path-to-firebase-adminsdk.json>
 */

const fs = require('fs');
const path = require('path');

const admin = require('firebase-admin');

function usage(exitCode = 0) {
  // Keep output short and copy/paste friendly.
  console.log('Usage: node firebase/scripts/promote-admin.js (--uid <UID> | --email <EMAIL>) [--serviceAccount <PATH>]');
  process.exit(exitCode);
}

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--help' || a === '-h') out.help = true;
    else if (a === '--uid') out.uid = argv[++i];
    else if (a === '--email') out.email = argv[++i];
    else if (a === '--serviceAccount') out.serviceAccount = argv[++i];
    else if (a.startsWith('--')) {
      console.error(`Unknown arg: ${a}`);
      usage(2);
    }
  }
  return out;
}

function findDefaultServiceAccountPath() {
  // Repo root is two directories up from firebase/scripts.
  const repoRoot = path.resolve(__dirname, '..', '..');

  // Common pattern: <project>-firebase-adminsdk-<suffix>.json
  const matches = fs
    .readdirSync(repoRoot)
    .filter((f) => /firebase-adminsdk-.*\.json$/i.test(f))
    .map((f) => path.join(repoRoot, f));

  if (matches.length === 1) return matches[0];
  if (matches.length === 0) {
    throw new Error(
      `No service account JSON found in repo root (${repoRoot}). Provide --serviceAccount <path>.`
    );
  }
  throw new Error(
    `Multiple service account JSON files found in repo root. Provide --serviceAccount <path>.\n${matches.join('\n')}`
  );
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) usage(0);

  const uid = (args.uid ?? '').trim();
  const email = (args.email ?? '').trim();

  if (!uid && !email) {
    console.error('Missing required: --uid or --email');
    usage(2);
  }

  const serviceAccountPath = path.resolve(
    args.serviceAccount ? args.serviceAccount : findDefaultServiceAccountPath()
  );

  if (!fs.existsSync(serviceAccountPath)) {
    throw new Error(`Service account JSON not found: ${serviceAccountPath}`);
  }

  // eslint-disable-next-line import/no-dynamic-require,global-require
  const serviceAccount = require(serviceAccountPath);

  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });

  let targetUid = uid;
  let targetEmail = null;

  if (!targetUid) {
    const user = await admin.auth().getUserByEmail(email);
    targetUid = user.uid;
    targetEmail = user.email ?? email;
  } else {
    try {
      const user = await admin.auth().getUser(targetUid);
      targetEmail = user.email ?? null;
    } catch (_) {
      // If the UID isn't in Auth, we still allow writing the Firestore doc, but it's usually a mistake.
      targetEmail = null;
    }
  }

  const userRef = admin.firestore().doc(`users/${targetUid}`);
  await userRef.set(
    {
      uid: targetUid,
      email: targetEmail,
      role: 'admin',
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: 'operator-script',
    },
    { merge: true }
  );

  console.log(`OK: promoted to admin: uid=${targetUid}${targetEmail ? ` email=${targetEmail}` : ''}`);
}

main().catch((err) => {
  console.error(`ERROR: ${err && err.message ? err.message : String(err)}`);
  process.exit(1);
});
