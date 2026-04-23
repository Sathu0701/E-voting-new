#!/usr/bin/env node

/**
 * Bootstrap an admin user without Cloud Functions:
 * - Ensures the Firebase Auth user exists (create if missing)
 * - Ensures Firestore `users/{uid}.role = "admin"`
 *
 * Usage:
 *   node firebase/scripts/bootstrap-admin.js --email admin@gmail.com --password-stdin
 *   echo "admin123" | node firebase/scripts/bootstrap-admin.js --email admin@gmail.com --password-stdin
 *
 * Or (not recommended because it leaks into shell history):
 *   node firebase/scripts/bootstrap-admin.js --email admin@gmail.com --password admin123
 *
 * Optional:
 *   --displayName "Admin"
 *   --serviceAccount <path-to-firebase-adminsdk.json>
 */

const fs = require('fs');
const path = require('path');

const admin = require('firebase-admin');

function usage(exitCode = 0) {
  console.log(
    'Usage: node firebase/scripts/bootstrap-admin.js --email <EMAIL> (--password <PWD> | --password-stdin) [--displayName <NAME>] [--serviceAccount <PATH>]'
  );
  process.exit(exitCode);
}

function parseArgs(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--help' || a === '-h') out.help = true;
    else if (a === '--email') out.email = argv[++i];
    else if (a === '--password') out.password = argv[++i];
    else if (a === '--password-stdin') out.passwordStdin = true;
    else if (a === '--displayName') out.displayName = argv[++i];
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

function readStdinAsString() {
  return new Promise((resolve, reject) => {
    let data = '';
    process.stdin.setEncoding('utf8');
    process.stdin.on('data', (chunk) => {
      data += chunk;
    });
    process.stdin.on('end', () => resolve(data));
    process.stdin.on('error', reject);
  });
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.help) usage(0);

  const email = String(args.email ?? '').trim();
  if (!email) {
    console.error('Missing required: --email');
    usage(2);
  }

  let password = args.password != null ? String(args.password) : null;
  if (!password && args.passwordStdin) {
    password = (await readStdinAsString()).trim();
  }

  if (!password) {
    console.error('Missing required: --password or --password-stdin');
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

  let userRecord;
  try {
    userRecord = await admin.auth().getUserByEmail(email);
  } catch (e) {
    if (String(e?.code ?? '').includes('auth/user-not-found')) {
      userRecord = await admin.auth().createUser({
        email,
        password,
        displayName: args.displayName ? String(args.displayName) : undefined,
      });
    } else {
      throw e;
    }
  }

  const uid = userRecord.uid;
  await admin.firestore().doc(`users/${uid}`).set(
    {
      uid,
      email: userRecord.email ?? email,
      name: userRecord.displayName ?? null,
      role: 'admin',
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: 'operator-script',
    },
    { merge: true }
  );

  console.log(`OK: bootstrapped admin: uid=${uid} email=${email}`);
}

main().catch((err) => {
  console.error(`ERROR: ${err && err.message ? err.message : String(err)}`);
  process.exit(1);
});
