// SPDX-License-Identifier: MIT
pragma solidity ^0.8.27;

import {Script, console} from "forge-std/Script.sol";
import {Crowdfunding} from "../src/CrowdFunding.sol";

/// @notice Deploys Crowdfunding. Reads the deployer key from the
///         PRIVATE_KEY environment variable — never hardcode it.
///
/// Usage (Sepolia):
///   forge script script/Deploy.s.sol \
///       --rpc-url $SEPOLIA_RPC_URL \
///       --private-key $PRIVATE_KEY \
///       --broadcast --verify
contract DeployScript is Script {
    function run() external returns (Crowdfunding) {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");

        vm.startBroadcast(deployerPrivateKey);
        Crowdfunding crowdfunding = new Crowdfunding();
        vm.stopBroadcast();

        console.log("Crowdfunding deployed at:", address(crowdfunding));
        return crowdfunding;
    }
}
