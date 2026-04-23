/*
 * Minimal Firebase emulator preflight.
 * - Writes setup docs to Firestore emulator
 * - Creates voteRequests and verifies Functions trigger updates requestStatus
 */

'use strict';

const admin = require('firebase-admin');

const projectId = process.env.FIREBASE_PROJECT_ID || 'e-voting-app-cb532';
const firestoreHost = process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';

process.env.GCLOUD_PROJECT = projectId;
process.env.FIRESTORE_EMULATOR_HOST = firestoreHost;

admin.initializeApp({ projectId });

const db = admin.firestore();

aSyncMain().catch((err) => {
  console.error('Preflight failed:', err);
  process.exitCode = 1;
});

async function aSyncMain() {
  console.log('Using projectId:', projectId);
  console.log('Using Firestore emulator:', firestoreHost);

  const adminUid = 'admin1';
  const uid = 'u1';

  // Ensure an admin exists for the adminRequests trigger.
  await db.doc(`users/${adminUid}`).set({
    role: 'admin',
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedBy: 'emulator-preflight',
  });

  // Validate adminRequests trigger: create election.
  const createElectionReq = await db.collection('adminRequests').add({
    actorUid: adminUid,
    action: 'createElection',
    name: `E2E Preflight Election ${Date.now()}`,
    startsAt: Date.now(),
    endsAt: Date.now() + 60 * 60 * 1000,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const createElectionRes = await waitForProcessedRequest(createElectionReq, 15000);
  console.log('adminRequests createElection status:', createElectionRes.requestStatus, createElectionRes.error || '');
  if (createElectionRes.requestStatus !== 'ok' || !createElectionRes.electionId) {
    throw new Error(
      `Expected createElection requestStatus=ok with electionId, got ${createElectionRes.requestStatus} (${createElectionRes.error || ''})`
    );
  }
  const electionId = String(createElectionRes.electionId);

  // Activate election.
  const setStatusReq = await db.collection('adminRequests').add({
    actorUid: adminUid,
    action: 'setElectionStatus',
    electionId,
    status: 'active',
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  const setStatusRes = await waitForProcessedRequest(setStatusReq, 15000);
  console.log('adminRequests setElectionStatus status:', setStatusRes.requestStatus, setStatusRes.error || '');
  if (setStatusRes.requestStatus !== 'ok') {
    throw new Error(
      `Expected setElectionStatus requestStatus=ok, got ${setStatusRes.requestStatus} (${setStatusRes.error || ''})`
    );
  }

  // Add candidate.
  const addCandidateReq = await db.collection('adminRequests').add({
    actorUid: adminUid,
    action: 'addCandidate',
    electionId,
    displayName: 'Candidate 1',
    party: '',
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });
  const addCandidateRes = await waitForProcessedRequest(addCandidateReq, 15000);
  console.log('adminRequests addCandidate status:', addCandidateRes.requestStatus, addCandidateRes.error || '');
  if (addCandidateRes.requestStatus !== 'ok' || !addCandidateRes.candidateId) {
    throw new Error(
      `Expected addCandidate requestStatus=ok with candidateId, got ${addCandidateRes.requestStatus} (${addCandidateRes.error || ''})`
    );
  }
  const candidateId = String(addCandidateRes.candidateId);

  // First request should succeed.
  const req1 = await db.collection('voteRequests').add({
    uid,
    electionId,
    candidateId,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const res1 = await waitForProcessedRequest(req1, 15000);
  console.log('voteRequests req1 status:', res1.requestStatus, res1.error || '');
  if (res1.requestStatus !== 'ok') {
    throw new Error(`Expected req1 requestStatus=ok, got ${res1.requestStatus} (${res1.error || ''})`);
  }

  // Second request should fail as duplicate.
  const req2 = await db.collection('voteRequests').add({
    uid,
    electionId,
    candidateId,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  const res2 = await waitForProcessedRequest(req2, 15000);
  console.log('voteRequests req2 status:', res2.requestStatus, res2.error || '');
  if (res2.requestStatus !== 'error') {
    throw new Error(`Expected req2 requestStatus=error (duplicate), got ${res2.requestStatus}`);
  }

  console.log('Preflight OK: trigger processed voteRequests and enforced duplicate vote detection.');
}

async function waitForProcessedRequest(docRef, timeoutMs) {
  const started = Date.now();
  while (Date.now() - started < timeoutMs) {
    const snap = await docRef.get();
    const data = snap.data() || {};
    if (data.requestStatus) return data;
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error(`Timed out waiting for requestStatus on ${docRef.path}`);
}
