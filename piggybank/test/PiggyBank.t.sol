// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {PiggyBank} from "../src/PiggyBank.sol";

contract PiggyBankTest is Test {
    PiggyBank piggy;
    address owner = address(0xA11CE);
    address alice = address(0xB0B);

    event Deposited(address indexed from, uint256 amount);
    event Withdrawn(address indexed to, uint256 amount);

    function setUp() public {
        vm.prank(owner);
        piggy = new PiggyBank();
        vm.deal(alice, 10 ether);
        vm.deal(owner, 1 ether);
    }

    function test_OwnerIsDeployer() public view {
        assertEq(piggy.owner(), owner);
    }

    function test_DepositIncreasesBalance() public {
        vm.prank(alice);
        piggy.deposit{value: 1 ether}();
        assertEq(piggy.balance(), 1 ether);
    }

    function test_DepositEmitsEvent() public {
        vm.expectEmit(true, false, false, true);
        emit Deposited(alice, 2 ether);
        vm.prank(alice);
        piggy.deposit{value: 2 ether}();
    }

    function test_RevertWhen_DepositZero() public {
        vm.prank(alice);
        vm.expectRevert(PiggyBank.ZeroDeposit.selector);
        piggy.deposit{value: 0}();
    }

    function test_OwnerCanWithdraw() public {
        vm.prank(alice);
        piggy.deposit{value: 3 ether}();

        uint256 before = owner.balance;
        vm.prank(owner);
        piggy.withdraw(1 ether);

        assertEq(owner.balance, before + 1 ether);
        assertEq(piggy.balance(), 2 ether);
    }

    function test_RevertWhen_NonOwnerWithdraws() public {
        vm.prank(alice);
        piggy.deposit{value: 1 ether}();

        vm.prank(alice);
        vm.expectRevert(PiggyBank.NotOwner.selector);
        piggy.withdraw(1 ether);
    }

    function test_RevertWhen_WithdrawTooMuch() public {
        vm.prank(alice);
        piggy.deposit{value: 1 ether}();

        vm.prank(owner);
        vm.expectRevert(PiggyBank.InsufficientBalance.selector);
        piggy.withdraw(2 ether);
    }

    function test_ReceiveAcceptsPlainTransfer() public {
        vm.prank(alice);
        (bool ok, ) = address(piggy).call{value: 1 ether}("");
        assertTrue(ok);
        assertEq(piggy.balance(), 1 ether);
    }

    function testFuzz_Deposit(uint96 amount) public {
        vm.assume(amount > 0 && amount <= 10 ether);
        vm.prank(alice);
        piggy.deposit{value: amount}();
        assertEq(piggy.balance(), amount);
    }
}
