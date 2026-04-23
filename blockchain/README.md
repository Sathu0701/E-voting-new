# Blockchain (Solidity)

This package contains the Solidity contract used to anchor vote commitments.

## Contract

- `VoteAnchor.sol` stores only a `bytes32` commitment per vote.
- Full vote data is stored in Firestore; only the commitment is recorded on-chain.

## Compile

```bash
cd blockchain
npm install
npm run compile
```

## Deploy (local hardhat)

```bash
npm run deploy:local
```

## Use with Firebase Functions

Set Firebase Functions config values:

- `chain.rpc_url`
- `chain.private_key`
- `chain.contract_address`

Then the admin UI can trigger anchoring of pending votes.
