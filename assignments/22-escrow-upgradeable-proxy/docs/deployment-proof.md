# Deployment & transaction proof (local Anvil)

Run on a local Anvil chain (chain ID 31337) with Foundry, exactly as the
assignment asks for deployment with Foundry. The same scripts deploy to a
testnet by changing `--rpc-url` and using a funded testnet key.

What this transcript proves, in order:
1. `DeployEscrow` deploys the EscrowV1 implementation + ERC1967 UUPS proxy.
2. Buyer creates an escrow (2 ETH, seller + arbitrator), deposits, seller accepts.
3. `UpgradeEscrow` upgrades the **same proxy address** to EscrowV2 with a 2.5% fee.
4. The live escrow survives the upgrade and the buyer releases funds:
   seller receives 1.95 ETH, treasury receives the 0.05 ETH fee, proxy ends at 0.

```text
Accounts: owner=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 buyer=0x70997970C51812dc3A010C7d01b50e0d17dc79C8 seller=0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC arbitrator=0x90F79bf6EB2c4f870365E785982E1f101E93b906 treasury=0x15d34AAf54267DB7D7c367839aaf71A00a2C6A65

$ OWNER=<owner> forge script .../DeployEscrow.s.sol:DeployEscrow --rpc-url http://127.0.0.1:8546 --private-key <anvil-test-key> --broadcast
No files changed, compilation skipped
Script ran successfully.

== Return ==
implementation: address 0x5FbDB2315678afecb367f032d93F642f64180aa3
proxy: address 0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

## Setting up 1 EVM.

==========================

Chain 31337

Estimated max fee per gas: 2.000000001 gwei
Estimated base fee per gas: 1 gwei
Estimated max priority fee per gas: 0.000000001 gwei

Estimated total gas used for script: 2278421

Estimated amount required: 0.004556842002278421 ETH

==========================


==========================

ONCHAIN EXECUTION COMPLETE & SUCCESSFUL.

Transactions saved to: /home/hatch/workspace/blockchain-bootcamp/broadcast/DeployEscrow.s.sol/31337/run-latest.json




Deployed contracts (chain 31337):
  EscrowV1      0x5FbDB2315678afecb367f032d93F642f64180aa3
  ERC1967Proxy  0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

EscrowV1 implementation: 0x5fbdb2315678afecb367f032d93f642f64180aa3
ERC1967 proxy (use this address): 0xe7f1725e7734ce288f8367e1bb143e90bb3f0512

$ cast call <proxy> 'version()(uint256)'
1

$ cast send <proxy> 'createEscrow(seller, arbitrator, 2 ether, 3 days, "Laptop sale")'  # as buyer
blockHash            0x53ead4de185d12ba721fee487ccaffad259621cc81039957c86d20f974acdcf3
blockNumber          3
contractAddress      
cumulativeGasUsed    172259
effectiveGasPrice    778428286
from                 0x70997970C51812dc3A010C7d01b50e0d17dc79C8
gasUsed              172259
logs                 [{"address":"0xe7f1725e7734ce288f8367e1bb143e90bb3f0512","topics":["0xcaf993c592f602a7d225c8556e07d471f93e7c0f2609647024e59018f5a521ac","0x0000000000000000000000000000000000000000000000000000000000000001","0x00000000000000000000000070997970c51812dc3a010c7d01b50e0d17dc79c8","0x0000000000000000000000003c44cdddb6a900fa2b585dd299e03d12fa4293bc"],"data":"0x00000000000000000000000090f79bf6eb2c4f870365e785982e1f101e93b9060000000000000000000000000000000000000000000000001bc16d674ec80000","blockHash":"0x53ead4de185d12ba721fee487ccaffad259621cc81039957c86d20f974acdcf3","blockNumber":"0x3","blockTimestamp":"0x6b1ff750","transactionHash":"0xd5840271f595530bed3b1d1ceb444c787fc3a1a6a107b26c4c715fd5b7a35489","transactionIndex":"0x0","logIndex":"0x0","removed":false}]
logsBloom            0x00000000000000000002000000000000000000000000000000000000000000000000000000000000000000000000000010000020000000000000000000140000000000000000000000000000000000000000004000040000000000000000000000000800000000000000000000000000000800000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000200000000000000000000000000000000000000000000000000000000000000000020000000000001000000000000000000000000000000040000000000000000000000000000000000001000000000000800000000000000000
root                 
status               1 (success)
transactionHash      0xd5840271f595530bed3b1d1ceb444c787fc3a1a6a107b26c4c715fd5b7a35489
transactionIndex     0
type                 2
blobGasPrice         
blobGasUsed          
to                   0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

$ cast send <proxy> 'depositFunds(1)' --value 2ether  # as buyer
blockHash            0x304bde0bec719b6e6faaa9d2b50631f7e6bd9d70f8f4bd48d0563d4bf4a04040
blockNumber          4
contractAddress      
cumulativeGasUsed    57039
effectiveGasPrice    682242178
from                 0x70997970C51812dc3A010C7d01b50e0d17dc79C8
gasUsed              57039
logs                 [{"address":"0xe7f1725e7734ce288f8367e1bb143e90bb3f0512","topics":["0x26679fa1f3868c950e9362f1106cf73f3318de0280e0411a3c68e4b463eadd4f","0x0000000000000000000000000000000000000000000000000000000000000001"],"data":"0x0000000000000000000000000000000000000000000000001bc16d674ec80000","blockHash":"0x304bde0bec719b6e6faaa9d2b50631f7e6bd9d70f8f4bd48d0563d4bf4a04040","blockNumber":"0x4","blockTimestamp":"0x6b1ff751","transactionHash":"0x8c5b9281c0eeed7324d4155d82aba06cc8518722e89386bfb65bcafd22a03135","transactionIndex":"0x0","logIndex":"0x0","removed":false}]
logsBloom            0x00000000000000000000000000000000000000000000000000000008000000000000000000100000000000000000000010000000000000000000000000040000000000000000000000000000000000000000000000040000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000080000001000000000000000000000000000000040000000000000000000000000000000000000000000000000800000000000000000
root                 
status               1 (success)
transactionHash      0x8c5b9281c0eeed7324d4155d82aba06cc8518722e89386bfb65bcafd22a03135
transactionIndex     0
type                 2
blobGasPrice         
blobGasUsed          
to                   0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

$ cast send <proxy> 'acceptEscrow(1)'  # as seller
blockHash            0x4132b3fe0b7f54179079b132c2dc909fe381a17c07652f3b9aa67b62b50e4803
blockNumber          5
contractAddress      
cumulativeGasUsed    39263
effectiveGasPrice    597286193
from                 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC
gasUsed              39263
logs                 [{"address":"0xe7f1725e7734ce288f8367e1bb143e90bb3f0512","topics":["0x5b9de403d7547e4bd846917bd9d9a9612804180bbc6094c59decdf7dba6a0760","0x0000000000000000000000000000000000000000000000000000000000000001"],"data":"0x","blockHash":"0x4132b3fe0b7f54179079b132c2dc909fe381a17c07652f3b9aa67b62b50e4803","blockNumber":"0x5","blockTimestamp":"0x6b1ff752","transactionHash":"0xd1ea29307d1cadc5fd6656a35885bcdfb13eed665194320663bf47e941e9965b","transactionIndex":"0x0","logIndex":"0x0","removed":false}]
logsBloom            0x00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000010000000000000000000000000040000000000000000000000000000000000000000000000040000000000000000000000000000000000000000000000000100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000002000000000000000000000000000000000000000000000000000000200000000000000000000000000000000000000001000000000000000000000000000000040000000000000000000000000000000000000000000000000800000000000000000
root                 
status               1 (success)
transactionHash      0xd1ea29307d1cadc5fd6656a35885bcdfb13eed665194320663bf47e941e9965b
transactionIndex     0
type                 2
blobGasPrice         
blobGasUsed          
to                   0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

$ cast balance <proxy>   # 2 ETH locked
2000000000000000000

$ PROXY_ADDRESS=<proxy> TREASURY=<treasury> FEE_BPS=250 forge script .../UpgradeEscrow.s.sol:UpgradeEscrow --broadcast  # as owner
No files changed, compilation skipped
Script ran successfully.

== Return ==
newImplementation: address 0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0

## Setting up 1 EVM.

==========================

Chain 31337

Estimated max fee per gas: 1.194572385 gwei
Estimated base fee per gas: 0.597286192 gwei
Estimated max priority fee per gas: 0.000000001 gwei

Estimated total gas used for script: 2350280

Estimated amount required: 0.0028075795850178 ETH

==========================


==========================

ONCHAIN EXECUTION COMPLETE & SUCCESSFUL.

Transactions saved to: /home/hatch/workspace/blockchain-bootcamp/broadcast/UpgradeEscrow.s.sol/31337/run-latest.json




Deployed contracts (chain 31337):
  EscrowV2  0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0

$ cast call <proxy> 'version()(uint256)'   # same proxy, now V2
2

$ cast call <proxy> 'escrowCount()(uint256)'   # escrow preserved
1

$ cast send <proxy> 'releaseFunds(1)'  # as buyer, after upgrade
blockHash            0xdea501f633f62670dfa1068082a6552f4d6ceb19fee08a208397f9dcb1a1bed9
blockNumber          8
contractAddress      
cumulativeGasUsed    67934
effectiveGasPrice    407160741
from                 0x70997970C51812dc3A010C7d01b50e0d17dc79C8
gasUsed              67934
logs                 [{"address":"0xe7f1725e7734ce288f8367e1bb143e90bb3f0512","topics":["0xf10cda68996dfb656d49ab0db3c62cc5f0849710633671a337171c3ad9255186","0x00000000000000000000000000000000000000000000000000b1a2bc2ec50000","0x00000000000000000000000015d34aaf54267db7d7c367839aaf71a00a2c6a65"],"data":"0x","blockHash":"0xdea501f633f62670dfa1068082a6552f4d6ceb19fee08a208397f9dcb1a1bed9","blockNumber":"0x8","blockTimestamp":"0x6b1ff755","transactionHash":"0x2bf9fd73952d48516aa5ed5bdd1aa97a2b8fcfed9ebf59dcafbe9ea8810b7626","transactionIndex":"0x0","logIndex":"0x0","removed":false},{"address":"0xe7f1725e7734ce288f8367e1bb143e90bb3f0512","topics":["0x6e3c6096795c8298a218b2cfb8bde42726ff7c9a3d27b4d3ba41ab7f74feb5fb","0x0000000000000000000000000000000000000000000000000000000000000001","0x0000000000000000000000003c44cdddb6a900fa2b585dd299e03d12fa4293bc"],"data":"0x0000000000000000000000000000000000000000000000001bc16d674ec80000","blockHash":"0xdea501f633f62670dfa1068082a6552f4d6ceb19fee08a208397f9dcb1a1bed9","blockNumber":"0x8","blockTimestamp":"0x6b1ff755","transactionHash":"0x2bf9fd73952d48516aa5ed5bdd1aa97a2b8fcfed9ebf59dcafbe9ea8810b7626","transactionIndex":"0x0","logIndex":"0x1","removed":false}]
logsBloom            0x00000000040000000000000000000000000000000000000000000000000000000000000000000000000000000000000010000000000000000000000000140000000000000000000000000400000000000000000000040000004000000000000000000100000000000000000000001000000801000010000000000000000000000000000000000000000002000000000000000000000000004000000100000000000000000000200000002000000000000000000000000000000000000000000000000000000000000000000000001000000000000000000000000000000044000000000000000000000000000000000000000000000000800000000000000000
root                 
status               1 (success)
transactionHash      0x2bf9fd73952d48516aa5ed5bdd1aa97a2b8fcfed9ebf59dcafbe9ea8810b7626
transactionIndex     0
type                 2
blobGasPrice         
blobGasUsed          
to                   0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512

$ cast balance <seller>   # 10000 + 1.95 ETH (2 ETH minus 2.5% fee, minus gas)
10001949976548752204241

$ cast balance <treasury>   # 10000.05 ETH (0.05 ETH fee)
10000050000000000000000

$ cast balance <proxy>   # 0, escrow settled
0
```
