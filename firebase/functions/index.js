const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const { Timestamp } = require('firebase-admin/firestore');
const crypto = require('crypto');
const { ethers } = require('ethers');

admin.initializeApp();

function requireAuth(context) {
  if (!context.auth) {
    throw new functions.https.HttpsError('unauthenticated', 'Authentication required.');
  }
  return context.auth;
}

async function requireAdmin(uid) {
  const userSnap = await admin.firestore().doc(`users/${uid}`).get();
  if (!userSnap.exists || userSnap.data()?.role !== 'admin') {
    throw new functions.https.HttpsError('permission-denied', 'Admin privileges required.');
  }
}

function nowTs() {
  return Timestamp.now();
}

function sha256Hex(input) {
  return crypto.createHash('sha256').update(input).digest('hex');
}

function electionVoterKey(electionId, uid) {
  const secret = functions.config().app?.voter_secret;
  if (!secret) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Missing app.voter_secret config (firebase functions:config:set app.voter_secret=...)'
    );
  }
  return sha256Hex(`${electionId}:${uid}:${secret}`);
}

async function writeAudit(action, actorUid, payload) {
  await admin.firestore().collection('auditLogs').add({
    action,
    actorUid,
    payload: payload ?? null,
    createdAt: nowTs(),
  });
}

function requireBootstrapSecret(provided) {
  const expected = functions.config().app?.bootstrap_secret;
  if (!expected) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Missing app.bootstrap_secret config (firebase functions:config:set app.bootstrap_secret=...)'
    );
  }
  if (!provided || String(provided) !== String(expected)) {
    throw new functions.https.HttpsError('permission-denied', 'Invalid bootstrap secret.');
  }
}

function slugify(input) {
  return String(input || '')
    .trim()
    .toUpperCase()
    .replace(/[^A-Z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
}

function stateIdFromName(stateName) {
  const normalized = slugify(stateName);
  return normalized ? normalized : null;
}

function districtIdFromNames(stateName, districtName) {
  const stateId = stateIdFromName(stateName);
  const districtId = slugify(districtName);
  if (!stateId || !districtId) return null;
  return `${stateId}_${districtId}`;
}

function buildRegionKey(stateId, districtId) {
  if (!stateId) return null;
  if (!districtId) return `IN_${stateId}`;
  return `IN_${stateId}_${districtId}`;
}

// One-time helper: promote a UID to admin using a deploy-time secret.
exports.bootstrapPromoteAdmin = functions.https.onCall(async (data, context) => {
  // Intentionally does NOT rely on auth; it relies on a one-time secret.
  // Operator should remove/rotate the secret after initial setup.
  requireBootstrapSecret(data?.bootstrapSecret);

  const targetUid = String(data?.targetUid ?? '').trim();
  if (!targetUid) {
    throw new functions.https.HttpsError('invalid-argument', 'targetUid is required.');
  }

  await admin.firestore().doc(`users/${targetUid}`).set(
    {
      role: 'admin',
      updatedAt: nowTs(),
      updatedBy: 'bootstrap',
    },
    { merge: true }
  );

  await writeAudit('admin.bootstrapPromote', 'bootstrap', { targetUid });
  return { ok: true };
});

exports.createElection = functions.https.onCall(async (data, context) => {
  const { uid } = requireAuth(context);
  await requireAdmin(uid);

  const name = String(data?.name ?? '').trim();
  const startsAt = data?.startsAt ? Timestamp.fromMillis(Number(data.startsAt)) : null;
  const endsAt = data?.endsAt ? Timestamp.fromMillis(Number(data.endsAt)) : null;

  if (!name) {
    throw new functions.https.HttpsError('invalid-argument', 'Election name is required.');
  }

  const docRef = await admin.firestore().collection('elections').add({
    name,
    status: 'draft',
    startsAt,
    endsAt,
    createdAt: nowTs(),
    createdBy: uid,
    updatedAt: nowTs(),
  });

  await writeAudit('election.create', uid, { electionId: docRef.id, name });

  return { electionId: docRef.id };
});

exports.setElectionStatus = functions.https.onCall(async (data, context) => {
  const { uid } = requireAuth(context);
  await requireAdmin(uid);

  const electionId = String(data?.electionId ?? '');
  const status = String(data?.status ?? ''); // draft|active|ended

  if (!electionId || !['draft', 'active', 'ended'].includes(status)) {
    throw new functions.https.HttpsError('invalid-argument', 'Invalid electionId/status.');
  }

  await admin.firestore().doc(`elections/${electionId}`).set(
    {
      status,
      updatedAt: nowTs(),
      updatedBy: uid,
    },
    { merge: true }
  );

  await writeAudit('election.status', uid, { electionId, status });
  return { ok: true };
});

exports.addCandidate = functions.https.onCall(async (data, context) => {
  const { uid } = requireAuth(context);
  await requireAdmin(uid);

  const electionId = String(data?.electionId ?? '');
  const displayName = String(data?.displayName ?? '').trim();
  const party = String(data?.party ?? '').trim();

  if (!electionId || !displayName) {
    throw new functions.https.HttpsError('invalid-argument', 'electionId and displayName are required.');
  }

  const docRef = await admin
    .firestore()
    .collection(`elections/${electionId}/candidates`)
    .add({
      displayName,
      party: party || null,
      createdAt: nowTs(),
      createdBy: uid,
    });

  await writeAudit('candidate.add', uid, { electionId, candidateId: docRef.id, displayName });
  return { candidateId: docRef.id };
});

exports.castVote = functions.https.onCall(async (data, context) => {
  const { uid } = requireAuth(context);

  const electionId = String(data?.electionId ?? '');
  const candidateId = String(data?.candidateId ?? '');

  if (!electionId || !candidateId) {
    throw new functions.https.HttpsError('invalid-argument', 'electionId and candidateId are required.');
  }

  const electionRef = admin.firestore().doc(`elections/${electionId}`);
  const voteKey = electionVoterKey(electionId, uid);
  const voterMarkerRef = admin.firestore().doc(`elections/${electionId}/voterMarkers/${voteKey}`);
  const voteRef = admin.firestore().collection(`elections/${electionId}/votes`).doc();

  const txResult = await admin.firestore().runTransaction(async (tx) => {
    const electionSnap = await tx.get(electionRef);
    if (!electionSnap.exists) {
      throw new functions.https.HttpsError('not-found', 'Election not found.');
    }

    const election = electionSnap.data();
    if (election.status !== 'active') {
      throw new functions.https.HttpsError('failed-precondition', 'Election is not active.');
    }

    const markerSnap = await tx.get(voterMarkerRef);
    if (markerSnap.exists) {
      throw new functions.https.HttpsError('already-exists', 'Duplicate vote detected.');
    }

    // Candidate must exist.
    const candidateRef = admin.firestore().doc(`elections/${electionId}/candidates/${candidateId}`);
    const candidateSnap = await tx.get(candidateRef);
    if (!candidateSnap.exists) {
      throw new functions.https.HttpsError('not-found', 'Candidate not found.');
    }

    // Maintain fast aggregates for live results (reads must happen before writes).
    const resultsRef = admin.firestore().doc(`elections/${electionId}/results/aggregate`);
    const resultsSnap = await tx.get(resultsRef);
    const prev = resultsSnap.exists ? resultsSnap.data() : { totalVotes: 0, perCandidate: {} };

    const createdAt = nowTs();

    // Commitment (for blockchain): hash of (electionId, candidateId, voteKey)
    const commitment = sha256Hex(`${electionId}:${candidateId}:${voteKey}`);

    tx.create(voterMarkerRef, {
      createdAt,
      // store only non-identifying marker
      uidHash: sha256Hex(uid),
    });

    tx.create(voteRef, {
      electionId,
      candidateId,
      createdAt,
      commitment,
      // No UID stored here (anonymous vote record)
      anchor: {
        status: 'pending',
        chainId: null,
        txHash: null,
      },
    });

    const perCandidate = { ...(prev.perCandidate ?? {}) };
    perCandidate[candidateId] = Number(perCandidate[candidateId] ?? 0) + 1;

    tx.set(
      resultsRef,
      {
        totalVotes: Number(prev.totalVotes ?? 0) + 1,
        perCandidate,
        updatedAt: createdAt,
      },
      { merge: true }
    );

    return { voteId: voteRef.id, commitment };
  });

  await writeAudit('vote.cast', uid, { electionId, candidateId, voteId: txResult.voteId });
  return txResult;
});

exports.anchorVoteOnChain = functions.https.onCall(async (data, context) => {
  // Admin-only to reduce attack surface and gas griefing.
  const { uid } = requireAuth(context);
  await requireAdmin(uid);

  const electionId = String(data?.electionId ?? '');
  const voteId = String(data?.voteId ?? '');

  if (!electionId || !voteId) {
    throw new functions.https.HttpsError('invalid-argument', 'electionId and voteId are required.');
  }

  const voteRef = admin.firestore().doc(`elections/${electionId}/votes/${voteId}`);
  const voteSnap = await voteRef.get();
  if (!voteSnap.exists) {
    throw new functions.https.HttpsError('not-found', 'Vote not found.');
  }

  const vote = voteSnap.data();
  if (vote.anchor?.status === 'anchored') {
    return { ok: true, alreadyAnchored: true };
  }

  const rpcUrl = functions.config().chain?.rpc_url;
  const privateKey = functions.config().chain?.private_key;
  const contractAddress = functions.config().chain?.contract_address;

  if (!rpcUrl || !privateKey || !contractAddress) {
    throw new functions.https.HttpsError(
      'failed-precondition',
      'Missing chain config (rpc_url/private_key/contract_address).'
    );
  }

  const provider = new ethers.JsonRpcProvider(rpcUrl);
  const wallet = new ethers.Wallet(privateKey, provider);

  const abi = [
    'function recordVoteCommitment(bytes32 commitment,string electionId,string voteId) external',
    'event VoteRecorded(bytes32 commitment,string electionId,string voteId,address recorder)'
  ];
  const contract = new ethers.Contract(contractAddress, abi, wallet);
  const commitment = String(vote.commitment ?? '');
  if (!commitment || commitment.length !== 64) {
    throw new functions.https.HttpsError('failed-precondition', 'Vote commitment is missing or invalid.');
  }

  const tx = await contract.recordVoteCommitment(`0x${commitment}`, electionId, voteId);
  const receipt = await tx.wait(1);
  const net = await provider.getNetwork();

  await voteRef.set(
    {
      anchor: {
        status: 'anchored',
        chainId: Number(net.chainId),
        txHash: receipt.hash,
        anchoredAt: nowTs(),
      },
      updatedAt: nowTs(),
    },
    { merge: true }
  );

  await writeAudit('vote.anchor', uid, { electionId, voteId, txHash: receipt.hash });
  return { ok: true, txHash: receipt.hash, chainId: Number(net.chainId) };
});

// --- Firestore request processors (fallback when callable client SDK is unavailable) ---
exports.processVoteRequest = functions.firestore
  .document('voteRequests/{requestId}')
  .onCreate(async (snap, context) => {
    const req = snap.data();
    const requestId = context.params.requestId;

    try {
      const uid = String(req.actorUid ?? req.uid ?? '').trim();
      const electionId = String(req.electionId ?? '').trim();
      const candidateId = String(req.candidateId ?? '').trim();

      if (!uid || !electionId || !candidateId) {
        throw new Error('actorUid/uid, electionId and candidateId are required');
      }

      const electionRef = admin.firestore().doc(`elections/${electionId}`);
      const voteKey = electionVoterKey(electionId, uid);
      const voterMarkerRef = admin.firestore().doc(`elections/${electionId}/voterMarkers/${voteKey}`);
      const voteRef = admin.firestore().collection(`elections/${electionId}/votes`).doc();

      const txResult = await admin.firestore().runTransaction(async (tx) => {
        const electionSnap = await tx.get(electionRef);
        if (!electionSnap.exists) throw new Error('Election not found');

        const election = electionSnap.data();
        if (election.status !== 'active') throw new Error('Election is not active');

        const markerSnap = await tx.get(voterMarkerRef);
        if (markerSnap.exists) throw new Error('Duplicate vote detected');

        const candidateRef = admin.firestore().doc(`elections/${electionId}/candidates/${candidateId}`);
        const candidateSnap = await tx.get(candidateRef);
        if (!candidateSnap.exists) throw new Error('Candidate not found');

        const resultsRef = admin.firestore().doc(`elections/${electionId}/results/aggregate`);
        const resultsSnap = await tx.get(resultsRef);
        const prev = resultsSnap.exists ? resultsSnap.data() : { totalVotes: 0, perCandidate: {} };

        const createdAt = nowTs();
        const commitment = sha256Hex(`${electionId}:${candidateId}:${voteKey}`);

        tx.create(voterMarkerRef, { createdAt, uidHash: sha256Hex(uid) });
        tx.create(voteRef, {
          electionId,
          candidateId,
          createdAt,
          commitment,
          anchor: { status: 'pending', chainId: null, txHash: null },
        });

        const perCandidate = { ...(prev.perCandidate ?? {}) };
        perCandidate[candidateId] = Number(perCandidate[candidateId] ?? 0) + 1;

        tx.set(
          resultsRef,
          {
            totalVotes: Number(prev.totalVotes ?? 0) + 1,
            perCandidate,
            updatedAt: createdAt,
          },
          { merge: true }
        );

        return { voteId: voteRef.id, commitment };
      });

      await writeAudit('vote.cast', uid, { electionId, candidateId, voteId: txResult.voteId, requestId });

      await snap.ref.set(
        {
          requestStatus: 'ok',
          voteId: txResult.voteId,
          commitment: txResult.commitment,
          processedAt: nowTs(),
        },
        { merge: true }
      );
    } catch (e) {
      await snap.ref.set(
        {
          requestStatus: 'error',
          error: e?.message ? String(e.message) : String(e),
          processedAt: nowTs(),
        },
        { merge: true }
      );
    }
  });

exports.processAdminRequest = functions.firestore
  .document('adminRequests/{requestId}')
  .onCreate(async (snap, context) => {
    const req = snap.data();
    const requestId = context.params.requestId;

    try {
      const actorUid = String(req.actorUid ?? '');
      const action = String(req.action ?? '');
      await requireAdmin(actorUid);

      if (action === 'createElection') {
        const name = String(req.name ?? '').trim();
        const startsAt = req.startsAt ? Timestamp.fromMillis(Number(req.startsAt)) : null;
        const endsAt = req.endsAt ? Timestamp.fromMillis(Number(req.endsAt)) : null;
        if (!name) throw new Error('Election name is required');

        const docRef = await admin.firestore().collection('elections').add({
          name,
          status: 'draft',
          startsAt,
          endsAt,
          createdAt: nowTs(),
          createdBy: actorUid,
          updatedAt: nowTs(),
        });
        await writeAudit('election.create', actorUid, { electionId: docRef.id, name, requestId });
        await snap.ref.set({ requestStatus: 'ok', electionId: docRef.id, processedAt: nowTs() }, { merge: true });
        return;
      }

      if (action === 'addCandidate') {
        const electionId = String(req.electionId ?? '');
        const displayName = String(req.displayName ?? '').trim();
        const party = String(req.party ?? '').trim();
        if (!electionId || !displayName) throw new Error('electionId and displayName required');

        const docRef = await admin
          .firestore()
          .collection(`elections/${electionId}/candidates`)
          .add({ displayName, party: party || null, createdAt: nowTs(), createdBy: actorUid });
        await writeAudit('candidate.add', actorUid, { electionId, candidateId: docRef.id, displayName, requestId });
        await snap.ref.set({ requestStatus: 'ok', candidateId: docRef.id, processedAt: nowTs() }, { merge: true });
        return;
      }

      if (action === 'setElectionStatus') {
        const electionId = String(req.electionId ?? '');
        const status = String(req.status ?? '');
        if (!electionId || !['draft', 'active', 'ended'].includes(status)) throw new Error('Invalid electionId/status');
        await admin.firestore().doc(`elections/${electionId}`).set(
          { status, updatedAt: nowTs(), updatedBy: actorUid },
          { merge: true }
        );
        await writeAudit('election.status', actorUid, { electionId, status, requestId });
        await snap.ref.set({ requestStatus: 'ok', processedAt: nowTs() }, { merge: true });
        return;
      }

      throw new Error('Unknown admin action');
    } catch (e) {
      await snap.ref.set(
        {
          requestStatus: 'error',
          error: e?.message ? String(e.message) : String(e),
          processedAt: nowTs(),
        },
        { merge: true }
      );
    }
  });

exports.processAnchorRequest = functions.firestore
  .document('anchorRequests/{requestId}')
  .onCreate(async (snap, context) => {
    const req = snap.data();
    const requestId = context.params.requestId;

    try {
      const actorUid = String(req.actorUid ?? '');
      const electionId = String(req.electionId ?? '');
      const limit = Math.min(Math.max(Number(req.limit ?? 10), 1), 50);
      await requireAdmin(actorUid);

      if (!electionId) throw new Error('electionId required');

      const rpcUrl = functions.config().chain?.rpc_url;
      const privateKey = functions.config().chain?.private_key;
      const contractAddress = functions.config().chain?.contract_address;
      if (!rpcUrl || !privateKey || !contractAddress) {
        throw new Error('Missing chain config (rpc_url/private_key/contract_address)');
      }

      const provider = new ethers.JsonRpcProvider(rpcUrl);
      const wallet = new ethers.Wallet(privateKey, provider);
      const abi = [
        'function recordVoteCommitment(bytes32 commitment,string electionId,string voteId) external',
      ];
      const contract = new ethers.Contract(contractAddress, abi, wallet);

      // Fetch pending votes.
      const pendingSnap = await admin
        .firestore()
        .collection(`elections/${electionId}/votes`)
        .where('anchor.status', '==', 'pending')
        .orderBy('createdAt', 'asc')
        .limit(limit)
        .get();

      const anchored = [];
      const failed = [];

      for (const doc of pendingSnap.docs) {
        const voteId = doc.id;
        const vote = doc.data();
        const commitment = String(vote.commitment ?? '');
        if (!commitment || commitment.length !== 64) {
          failed.push({ voteId, error: 'Invalid commitment' });
          continue;
        }

        try {
          const tx = await contract.recordVoteCommitment(`0x${commitment}`, electionId, voteId);
          const receipt = await tx.wait(1);
          const net = await provider.getNetwork();
          await doc.ref.set(
            {
              anchor: {
                status: 'anchored',
                chainId: Number(net.chainId),
                txHash: receipt.hash,
                anchoredAt: nowTs(),
              },
            },
            { merge: true }
          );
          anchored.push({ voteId, txHash: receipt.hash });
        } catch (e) {
          failed.push({ voteId, error: e?.message ? String(e.message) : String(e) });
        }
      }

      await writeAudit('vote.anchor.batch', actorUid, { electionId, requestId, anchoredCount: anchored.length, failedCount: failed.length });

      await snap.ref.set(
        {
          requestStatus: 'ok',
          anchored,
          failed,
          processedAt: nowTs(),
        },
        { merge: true }
      );
    } catch (e) {
      await snap.ref.set(
        {
          requestStatus: 'error',
          error: e?.message ? String(e.message) : String(e),
          processedAt: nowTs(),
        },
        { merge: true }
      );
    }
  });
