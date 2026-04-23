#!/usr/bin/env node

/**
 * Set a user's role by writing `users/{uid}.role = "admin" | "voter"`.
 *
 * Why:
 * - Admin access is controlled by Firestore rules + `users/{uid}.role`.
 * - During testing you may want to flip an account between roles.
 *
 * Usage:
 *   node firebase/scripts/set-role.js --uid <UID> --role admin
 *   node firebase/scripts/set-role.js --uid <UID> --role voter --district "Belgaum"
 *   node firebase/scripts/set-role.js --email someone@example.com --role admin
 *
 * Optional:
 *   --district <DISTRICT>   (recommended/required for voter if user has no district yet)
 *   --serviceAccount <path-to-firebase-adminsdk.json>
 */

const fs = require('fs');
const path = require('path');

const admin = require('firebase-admin');

function usage(exitCode = 0) {
  console.log(
    'Usage: node firebase/scripts/set-role.js (--uid <UID> | --email <EMAIL>) --role <admin|voter> [--district <DISTRICT>] [--serviceAccount <PATH>]'
  );
  process.exit(exitCode);
}

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--help' || a === '-h') out.help = true;
    else if (a === '--uid') out.uid = argv[++i];
    else if (a === '--email') out.email = argv[++i];
    else if (a === '--role') out.role = argv[++i];
    else if (a === '--district') out.district = argv[++i];
    else if (a === '--serviceAccount') out.serviceAccount = argv[++i];
    else if (a.startsWith('--')) {
      console.error(`Unknown arg: ${a}`);
      usage(2);
    }
  }
  return out;
}

function findDefaultServiceAccountPath() {
  const repoRoot = path.resolve(__dirname, '..', '..');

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

function normalizeRole(role) {
  const r = String(role ?? '').trim().toLowerCase();
  if (r === 'admin' || r === 'voter') return r;
  return null;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) usage(0);

  const uid = (args.uid ?? '').trim();
  const email = (args.email ?? '').trim();
  const role = normalizeRole(args.role);
  const district = (args.district ?? '').trim();

  if (!uid && !email) {
    console.error('Missing required: --uid or --email');
    usage(2);
  }
  if (!role) {
    console.error('Missing/invalid: --role (admin|voter)');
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
      targetEmail = null;
    }
  }

  const userRef = admin.firestore().doc(`users/${targetUid}`);
  const snap = await userRef.get();
  const existing = snap.exists ? snap.data() : {};

  const next = {
    uid: targetUid,
    email: targetEmail ?? existing.email ?? null,
    role,
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedBy: 'operator-script',
  };

  if (role === 'voter') {
    const existingDistrict = typeof existing.district === 'string' ? existing.district.trim() : '';
    const finalDistrict = district || existingDistrict;
    if (!finalDistrict) {
      throw new Error(
        'Setting role=voter requires a district. Provide --district "<DISTRICT>" (or ensure the user doc already has a district).'
      );
    }
    next.district = finalDistrict;
    if (existing.isVerified === undefined && existing.verified === undefined) {
      next.isVerified = false;
    }
  }

  await userRef.set(next, { merge: true });
  console.log(
    `OK: set role=${role}: uid=${targetUid}${targetEmail ? ` email=${targetEmail}` : ''}${
      role === 'voter' ? ` district=${next.district}` : ''
    }`
  );
}

main().catch((err) => {
  console.error(`ERROR: ${err && err.message ? err.message : String(err)}`);
  process.exit(1);
});
