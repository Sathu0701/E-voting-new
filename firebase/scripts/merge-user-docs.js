#!/usr/bin/env node

/**
 * Merge Firestore user profile docs: users/{fromUid} -> users/{toUid}.
 *
 * Why:
 * - If the same person accidentally ended up with multiple Firebase Auth UIDs
 *   (e.g., email/password vs phone OTP created separate accounts), Firestore
 *   role/profile data may exist under both `users/{uid}` docs.
 * - Client-side Firebase Auth linking prevents *new* duplicates, but it cannot
 *   automatically merge two already-existing accounts in a safe way.
 * - This operator script merges Firestore docs so the app uses ONE source of truth.
 *
 * Usage:
 *   node firebase/scripts/merge-user-docs.js --fromUid <UID> --toUid <UID> [--deleteFrom true|false]
 *   node firebase/scripts/merge-user-docs.js --fromEmail a@b.com --toEmail c@d.com
 *
 * Optional:
 *   --serviceAccount <path-to-firebase-adminsdk.json>
 */

const fs = require('fs');
const path = require('path');

const admin = require('firebase-admin');

function usage(exitCode = 0) {
  console.log(
    'Usage: node firebase/scripts/merge-user-docs.js (--fromUid <UID> | --fromEmail <EMAIL>) (--toUid <UID> | --toEmail <EMAIL>) [--deleteFrom true|false] [--serviceAccount <PATH>]'
  );
  process.exit(exitCode);
}

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--help' || a === '-h') out.help = true;
    else if (a === '--fromUid') out.fromUid = argv[++i];
    else if (a === '--toUid') out.toUid = argv[++i];
    else if (a === '--fromEmail') out.fromEmail = argv[++i];
    else if (a === '--toEmail') out.toEmail = argv[++i];
    else if (a === '--deleteFrom') out.deleteFrom = argv[++i];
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
    throw new Error(`No service account JSON found in repo root (${repoRoot}). Provide --serviceAccount <path>.`);
  }
  throw new Error(
    `Multiple service account JSON files found in repo root. Provide --serviceAccount <path>.\n${matches.join('\n')}`
  );
}

function parseBool(v, defaultValue) {
  if (v === undefined || v === null || v === '') return defaultValue;
  const s = String(v).trim().toLowerCase();
  if (s === 'true' || s === '1' || s === 'yes' || s === 'y') return true;
  if (s === 'false' || s === '0' || s === 'no' || s === 'n') return false;
  return defaultValue;
}

function mergePreferTo(toData, fromData) {
  // Prefer existing values on the destination doc, fill missing from source.
  const merged = { ...fromData, ...toData };

  // Keep uid consistent with document id.
  if (typeof toData.uid === 'string' && toData.uid.trim()) merged.uid = toData.uid;

  // Explicit handling: do not accidentally downgrade/upgrade role silently.
  if (fromData.role && toData.role && fromData.role !== toData.role) {
    merged.role = toData.role;
    merged.roleMergeNote = {
      fromRole: fromData.role,
      toRole: toData.role,
      chosen: 'to',
      mergedAt: admin.firestore.FieldValue.serverTimestamp(),
    };
  }

  return merged;
}

async function resolveUid({ uid, email }) {
  const u = (uid ?? '').trim();
  const e = (email ?? '').trim();
  if (u) return u;
  if (!e) return null;
  const user = await admin.auth().getUserByEmail(e);
  return user.uid;
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) usage(0);

  const deleteFrom = parseBool(args.deleteFrom, false);

  const serviceAccountPath = path.resolve(args.serviceAccount ? args.serviceAccount : findDefaultServiceAccountPath());
  if (!fs.existsSync(serviceAccountPath)) {
    throw new Error(`Service account JSON not found: ${serviceAccountPath}`);
  }

  // eslint-disable-next-line import/no-dynamic-require,global-require
  const serviceAccount = require(serviceAccountPath);

  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });

  const fromUid = await resolveUid({ uid: args.fromUid, email: args.fromEmail });
  const toUid = await resolveUid({ uid: args.toUid, email: args.toEmail });

  if (!fromUid || !toUid) {
    console.error('Missing required: --fromUid/--fromEmail and --toUid/--toEmail');
    usage(2);
  }

  if (fromUid === toUid) {
    throw new Error('fromUid and toUid are the same; nothing to merge.');
  }

  const db = admin.firestore();
  const fromRef = db.doc(`users/${fromUid}`);
  const toRef = db.doc(`users/${toUid}`);

  const [fromSnap, toSnap] = await Promise.all([fromRef.get(), toRef.get()]);
  if (!fromSnap.exists) {
    throw new Error(`Source doc does not exist: users/${fromUid}`);
  }

  const fromData = fromSnap.data() ?? {};
  const toData = toSnap.exists ? toSnap.data() ?? {} : {};

  const merged = mergePreferTo(toData, fromData);
  merged.uid = toUid;
  merged.updatedAt = admin.firestore.FieldValue.serverTimestamp();
  merged.updatedBy = 'operator-script:merge-user-docs';
  merged.mergedFromUid = fromUid;

  await toRef.set(merged, { merge: true });

  if (deleteFrom) {
    await fromRef.delete();
  }

  console.log(
    `OK: merged users doc: from=users/${fromUid} -> to=users/${toUid} deleteFrom=${deleteFrom ? 'true' : 'false'}`
  );
}

main().catch((err) => {
  console.error(`ERROR: ${err && err.message ? err.message : String(err)}`);
  process.exit(1);
});
