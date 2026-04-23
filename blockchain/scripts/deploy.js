const hre = require('hardhat');

async function main() {
  const VoteAnchor = await hre.ethers.getContractFactory('VoteAnchor');
  const contract = await VoteAnchor.deploy();
  await contract.waitForDeployment();

  const address = await contract.getAddress();
  console.log('VoteAnchor deployed to:', address);
}

main().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
