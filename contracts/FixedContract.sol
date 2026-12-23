// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

interface IERC20Basic {
    function transferFrom(address from, address to, uint256 value) external returns (bool);
    function transfer(address to, uint256 value) external returns (bool);
    /* TAMBAH FUNCTION balanceOf untuk validasi sebelum di input ke address Escrow */
    function balanceOf(address account) external view returns (uint256); 
}

contract FixedSimpleEscrow is ReentrancyGuard {
    IERC20Basic public token;
    mapping(address => uint256) public balances;
    
    /* INFO EVENT EMIT / LAPORAN */
    event Deposit(address indexed user, uint256 diminta, uint256 diterima);
    event Withdraw(address indexed user, uint256 diminta, uint256 diterima);

    constructor(IERC20Basic _token) {
        token = _token;
    }

    function deposit(uint256 amount) external nonReentrant {
        /* PASANG SAFETY CEK TOTAL TOKEN SEBELUM DI TF */
        uint256 totalTokenSebelum = token.balanceOf(address(this));
        
        require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
        
        /* PASANG SAFETY CEK TOTAL TOKEN SETELAH DI KIRIM */
        uint256 totalTokenSesudah = token.balanceOf(address(this));
        
        balances[msg.sender] += (totalTokenSesudah - totalTokenSebelum); // TAMBAHKAN SALDO TOKEN DARI RILL TRANSAKSI BUKAN DARI PARAMATER
    
        /* RETURN LAPORAN */
        emit Deposit(msg.sender, amount, totalTokenSesudah - totalTokenSebelum);
    }

    function withdraw(uint256 amount) external nonReentrant {
        /* CEK SALDO AKUN SEBELUM DI WITHDRAW */
        uint256 saldoAkunSebelumTF = token.balanceOf(msg.sender);

        require(balances[msg.sender] >= amount, "Insufficient");
        balances[msg.sender] -= amount;
        require(token.transfer(msg.sender, amount), "Transfer failed");

        /* CEK SALDO AKUN SESUDAH DI WITHDRAW */
        uint256 saldoAkunSesudahTF = token.balanceOf(msg.sender);

        /* RETURN LAPORAN */
        emit Withdraw(msg.sender, amount, saldoAkunSesudahTF - saldoAkunSebelumTF);
    }
}