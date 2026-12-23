# Fee-on-Transfer Token Accounting Mismatch

Tugas mata kuliah **Blockchain and Fintech**

| | |
|---|---|
| Nama | Haikal Raditya Fadhilah |
| NPM | 26.51.1990 |
| Program | S2 Informatika |
| Kampus | Universitas Amikom Yogyakarta |
| Topik | Mencari *vulnerable code*: Fee-on-Transfer Token Accounting Mismatch |

## Ringkasan

Sebagian token ERC-20 memotong fee pada setiap transfer, sehingga jumlah yang diterima lebih kecil daripada jumlah yang dikirim. Kontrak escrow yang mencatat saldo dari parameter `amount` akan mencatat lebih banyak daripada token yang benar-benar dimiliki.

## Struktur Proyek

| File | Fungsi |
|---|---|
| `contracts/Token.sol` | Token ERC-20 "TOKEN HAIKAL" (HRF) dengan fee admin |
| `contracts/VulnerableContract.sol` | Escrow yang rentan (`SimpleEscrow`) |
| `contracts/FixedContract.sol` | Escrow yang sudah ditambal (`FixedSimpleEscrow`) |
| `test/EscrowTest.t.sol` | Test Foundry untuk kedua escrow |

`Token.sol` mengirim fee ke `pemilik` jika pengirim dan penerima sama-sama bukan `pemilik`. Ini juga berlaku saat *mint*, jika deployer bukan `pemilik`.

## Celah Keamanan

### 1. Saldo dicatat dari parameter (celah utama)

Lokasi: `VulnerableContract.sol`, fungsi `deposit`.

```solidity
require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
balances[msg.sender] += amount; // salah: yang diterima bisa kurang dari amount
```

Contoh dengan fee 10%: user deposit 100, escrow menerima 90, tetapi saldo tercatat 100.

### 2. Dampak celah

- **Penarikan penuh gagal.** Satu-satunya depositor tidak bisa menarik 100 karena escrow hanya memegang 90.
- **Dana user lain terpakai.** Jika Alice dan Bob masing-masing deposit 100, escrow memegang 180. Alice menarik 100, tersisa 80, padahal saldo Bob tercatat 100.
- **Insolvensi.** Total saldo tercatat lebih besar daripada token yang tersedia, dan selisihnya bertambah setiap ada deposit kena fee.

## Perbaikan di `FixedContract.sol`

### 1. Mencatat token yang benar-benar diterima (tambalan utama)

```solidity
uint256 totalTokenSebelum = token.balanceOf(address(this));
require(token.transferFrom(msg.sender, address(this), amount), "Transfer failed");
uint256 totalTokenSesudah = token.balanceOf(address(this));
balances[msg.sender] += (totalTokenSesudah - totalTokenSebelum);
```

### 2. Perubahan pendukung

- Menambahkan `balanceOf` pada interface `IERC20Basic`.
- Menambahkan `ReentrancyGuard` dan `nonReentrant` pada `deposit` dan `withdraw`. Ini penting karena pengukuran selisih saldo bisa keliru jika `deposit` dipanggil ulang di tengah transfer.
- Menambahkan event `Deposit` dan `Withdraw` yang mencatat jumlah diminta dan jumlah diterima.

### Batasan

- Fee token tetap berlaku saat `withdraw`. Dari saldo 90, user menerima 81.
- Token yang `transfer`-nya tidak mengembalikan `bool` belum didukung (bisa memakai `SafeERC20`).
- Token *rebasing* (saldo berubah sendiri) belum ditangani.

## Instalasi dan Clone

### Prasyarat

- Git
- Foundry (di Windows gunakan Git Bash atau WSL)

```bash
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### Clone

Ganti `<url-repo>` dan `<nama-folder>` sesuai repository.

```bash
git clone --recurse-submodules <url-repo>
cd <nama-folder>
```

Jika sudah terlanjur clone tanpa submodule:

```bash
git submodule update --init --recursive
```

Jika `lib/` masih kosong:

```bash
forge install foundry-rs/forge-std
forge install OpenZeppelin/openzeppelin-contracts
```

### Build dan Test

```bash
forge build
forge test -vv
```

## Memilih Kontrak yang Diuji

Di `test/EscrowTest.t.sol`, aktifkan satu baris saja:

```solidity
string constant TARGET = "VulnerableContract.sol:SimpleEscrow";
// string constant TARGET = "FixedContract.sol:FixedSimpleEscrow";
```

## Hasil yang Diharapkan

Fee admin 10%, deposit 100 token.

| Test | Vulnerable | Fixed |
|---|---|---|
| `test_Deposit_SaldoCocokDenganTokenDiterima` | FAIL | PASS |
| `test_Deposit_FeeMasukKeAdmin` | PASS | PASS |
| `test_Withdraw_SeluruhSaldo` | FAIL | PASS |
| `test_DuaUser_DanaBobTetapAman` | FAIL | PASS |
| `test_AdminDeposit_TanpaFee` | PASS | PASS |
| `test_Withdraw_MelebihiSaldo_Revert` | PASS | PASS |
| `test_Withdraw_Sebagian_KenaFee` | PASS | PASS |
| **Total** | **4 pass, 3 fail** | **7 pass, 0 fail** |

FAIL pada versi Vulnerable memang disengaja: test tersebut membuktikan adanya celah.