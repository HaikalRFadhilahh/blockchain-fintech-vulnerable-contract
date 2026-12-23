// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract Token is ERC20 {
    address private pemilik;
    uint256 private persenanAdmin;

    constructor(address _creator, uint256 _persenanAdmin) ERC20("TOKEN HAIKAL", "HRF") {
        pemilik = _creator; // SETTING ADDRESS DARI PEMILIKI TOKEN
        persenanAdmin = _persenanAdmin; // SETTING PERSENAN ADMIN
        _mint(msg.sender, 1000); // INIT KE PEMBUAT TOKEN DAPET 1000 TOKEN
    }

    function _update(address from, address to, uint256 value) internal override {
        if (from != pemilik && to != pemilik) { // KALAU PENGIRIM / PENERIMA BUKAN ADMIN POTONG PAJAK
            uint256 fee = (value * persenanAdmin) / 100;  // JIKA MISAL SETIAP TRANSAKSI TOKEN DIPOTONG ADMIN / GAS FEE
            super._update(from, pemilik, fee);     // AKAL-AKALAN PEMBUAT TOKEN GAS FEE DI KIRIM KE PEMBUAT / PEMILIK / PEMBUAT TOKEN
            value -= fee;  // KURANGI JUMLAH TOKEN DENGAN FEE
        }
        super._update(from, to, value); // KIRIM SALDO YANG TELAH DI KURANGI 
    }
}