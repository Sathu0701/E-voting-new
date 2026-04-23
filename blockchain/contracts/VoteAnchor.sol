// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @title VoteAnchor
/// @notice Stores compact vote commitments (hashes) for transparency and tamper-evidence.
/// @dev Full vote data stays off-chain (Firestore). This contract anchors only a commitment.
contract VoteAnchor {
    address public owner;

    event VoteRecorded(bytes32 commitment, string electionId, string voteId, address recorder);

    error NotOwner();
    error AlreadyRecorded();

    mapping(bytes32 => bool) public recordedCommitments;

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    function transferOwnership(address newOwner) external onlyOwner {
        owner = newOwner;
    }

    /// @notice Record a vote commitment.
    /// @param commitment Hash commitment computed off-chain.
    /// @param electionId Firestore election id (for event traceability).
    /// @param voteId Firestore vote document id (for event traceability).
    function recordVoteCommitment(bytes32 commitment, string calldata electionId, string calldata voteId)
        external
        onlyOwner
    {
        if (recordedCommitments[commitment]) revert AlreadyRecorded();
        recordedCommitments[commitment] = true;
        emit VoteRecorded(commitment, electionId, voteId, msg.sender);
    }
}
