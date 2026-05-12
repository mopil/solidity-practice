// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";
import {PiggyBank} from "../src/PiggyBank.sol";

contract DeployPiggyBank is Script {
    function run() external returns (PiggyBank piggy) {
        vm.startBroadcast();
        piggy = new PiggyBank();
        vm.stopBroadcast();

        console.log("PiggyBank deployed at:", address(piggy));
        console.log("Owner:", piggy.owner());
    }
}
