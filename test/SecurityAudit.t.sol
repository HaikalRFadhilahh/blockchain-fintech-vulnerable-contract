// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {Token} from "../contracts/Token.sol";

// Interface yang sama-sama dimiliki SimpleEscrow dan FixedSimpleEscrow
interface IEscrow {
    function deposit(uint256 amount) external;
    function withdraw(uint256 amount) external;
    function balances(address user) external view returns (uint256);
}

contract SecurityAudit is Test {
    // ===== PILIH TARGET: aktifkan satu baris saja =====
    // string constant TARGET = "VulnerableContract.sol:SimpleEscrow";
    string constant TARGET = "FixedContract.sol:FixedSimpleEscrow";
    // ==================================================

    Token token;
    IEscrow escrow;

    address admin = makeAddr("admin");
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    uint256 constant FEE = 10;      // persen
    uint256 constant AMOUNT = 100;

    function setUp() public {
        // Deploy sebagai admin supaya mint 1000 token tidak kena fee
        vm.startPrank(admin);
        token = new Token(admin, FEE);
        token.transfer(alice, AMOUNT); // dari admin: bebas fee
        token.transfer(bob, AMOUNT);
        vm.stopPrank();

        escrow = IEscrow(deployCode(TARGET, abi.encode(address(token))));
        emit log_named_string("Target", TARGET);
    }

    function _deposit(address user, uint256 amount) internal {
        vm.startPrank(user);
        token.approve(address(escrow), amount);
        escrow.deposit(amount);
        vm.stopPrank();
    }

    function _held() internal view returns (uint256) {
        return token.balanceOf(address(escrow));
    }

    // MISMATCH: saldo tercatat harus sama dengan token yang benar-benar diterima
    function test_Deposit_SaldoCocokDenganTokenDiterima() public {
        _deposit(alice, AMOUNT);
        assertEq(escrow.balances(alice), _held(), "MISMATCH: saldo tercatat != token di escrow");
    }

    function test_Deposit_FeeMasukKeAdmin() public {
        uint256 sebelum = token.balanceOf(admin);
        _deposit(alice, AMOUNT);
        assertEq(token.balanceOf(admin) - sebelum, 10);
        assertEq(_held(), 90);
    }

    // User harus bisa menarik seluruh saldo yang tercatat
    function test_Withdraw_SeluruhSaldo() public {
        _deposit(alice, AMOUNT);
        uint256 saldo = escrow.balances(alice);

        vm.prank(alice);
        escrow.withdraw(saldo);

        assertEq(escrow.balances(alice), 0);
        assertEq(token.balanceOf(alice), saldo - (saldo * FEE) / 100);
    }

    // Penarikan Alice tidak boleh memakan dana Bob
    function test_DuaUser_DanaBobTetapAman() public {
        _deposit(alice, AMOUNT);
        _deposit(bob, AMOUNT);

        uint256 saldoAlice = escrow.balances(alice);
        vm.prank(alice);
        escrow.withdraw(saldoAlice);

        uint256 saldoBob = escrow.balances(bob);
        assertGe(_held(), saldoBob, "Dana Bob terpakai oleh Alice");

        vm.prank(bob);
        escrow.withdraw(saldoBob);
    }

    function test_AdminDeposit_TanpaFee() public {
        _deposit(admin, AMOUNT);
        assertEq(escrow.balances(admin), AMOUNT);
        assertEq(_held(), AMOUNT);
    }

    function test_Withdraw_MelebihiSaldo_Revert() public {
        _deposit(alice, AMOUNT);
        uint256 lebih = escrow.balances(alice) + 1;

        vm.expectRevert(bytes("Insufficient"));
        vm.prank(alice);
        escrow.withdraw(lebih);
    }

    function test_Withdraw_Sebagian_KenaFee() public {
        _deposit(alice, AMOUNT);

        vm.prank(alice);
        escrow.withdraw(50);

        assertEq(token.balanceOf(alice), 45);
        assertEq(_held(), 40);
    }
}