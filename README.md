# Crowdfunding Smart Contract

## Overview

Crowdfunding Smart Contract adalah smart contract berbasis Ethereum yang memungkinkan pengguna untuk membuat kampanye penggalangan dana (crowdfunding), menerima donasi dari pengguna lain, dan mengelola dana berdasarkan apakah target dana tercapai atau tidak.

Project ini sekarang berupa Foundry project lengkap (bukan cuma 1 file `.sol`), dengan test suite dan deployment script ke Sepolia testnet.

---

## Project Structure

```
crowdfunding-foundry/
├── foundry.toml
├── remappings.txt
├── src/
│   └── CrowdFunding.sol
├── test/
│   └── CrowdFunding.t.sol
└── script/
    └── Deploy.s.sol
```

---

## Features

* Membuat campaign crowdfunding
* Donasi ke campaign
* Campaign memiliki target dana dan deadline
* Jika target tercapai → creator bisa menerima dana
* Jika target tidak tercapai → donatur bisa refund
* Creator bisa membatalkan campaign — donatur bisa refund **langsung**, tanpa menunggu deadline asli
* Proteksi Reentrancy Attack
* Validasi panjang title/description untuk membatasi gas cost
* Creator tidak bisa berdonasi ke campaign miliknya sendiri
* Event logging untuk semua aktivitas penting

---

## Perubahan dari versi sebelumnya (security & hardening)

| Isu | Perbaikan |
|---|---|
| **[High]** Dana donatur terkunci sampai deadline asli meski campaign sudah dibatalkan | Ditambah flag `isCancelled` terpisah dari `isActive`; `refund()` cek `isCancelled` duluan sebelum cek deadline |
| **[Low]** `getCampaignDetails()` redundan | Dihapus — `campaigns` public mapping sudah otomatis generate getter yang sama |
| **[Low]** Tidak ada batas panjang `title`/`description` | Ditambah `MAX_TITLE_LENGTH` (100) dan `MAX_DESCRIPTION_LENGTH` (1000) |
| **[Low]** Creator bisa donasi ke campaign sendiri | Ditambah `require(msg.sender != campaign.creator)` di `contribute()` |
| — | Ditambah `require(campaign.creator != address(0))` di `contribute()` dan `refund()` untuk cek campaign valid |

---

## Smart Contract Structure

### Struct: Campaign

```solidity
struct Campaign {
    address payable creator;
    string title;
    string description;
    uint256 targetAmount;
    uint256 collectedAmount;
    uint256 deadline;
    bool isActive;
    bool isCancelled;
}
```

### Mapping

```solidity
mapping(uint256 => Campaign) public campaigns;
mapping(uint256 => mapping(address => uint256)) public contributions;
```

### Reentrancy Guard

```solidity
modifier noReentrant() {
    require(!locked, "Reentrancy attack!");
    locked = true;
    _;
    locked = false;
}
```

---

## Functions

| Function | Deskripsi |
|---|---|
| `createCampaign(title, description, targetAmount, durationInDays)` | Membuat campaign baru |
| `contribute(campaignId)` (payable) | Donasi ke campaign |
| `closeCampaign(campaignId)` | Finalisasi setelah deadline — kirim dana ke creator jika target tercapai |
| `refund(campaignId)` | Refund untuk donatur jika campaign gagal atau dibatalkan |
| `cancelCampaign(campaignId)` | Creator membatalkan campaign — donatur bisa langsung refund |

---

## Events

| Event | Fungsi |
|---|---|
| `CampaignCreated` | Saat campaign dibuat |
| `ContributionMade` | Saat ada donasi |
| `CampaignClosed` | Saat campaign ditutup |
| `RefundIssued` | Saat refund dilakukan |
| `CampaignCancelled` | Saat campaign dibatalkan |

---

## Security Features

* Reentrancy Guard (`noReentrant`)
* Access Control (`onlyCreator`)
* Checks-Effects-Interactions pattern di `closeCampaign()` dan `refund()`
* Menggunakan `call()` bukan `transfer()`
* Batas panjang string untuk mencegah gas griefing
* Refund tersedia segera setelah cancellation, bukan menunggu deadline asli

---

## Setup & Testing (Foundry)

```bash
# install dependency
forge install foundry-rs/forge-std --no-commit

# compile
forge build

# jalankan test suite (termasuk fuzz test)
forge test -vvv
```

## Deploy ke Sepolia

Set environment variable dulu (jangan hardcode private key):

```bash
export PRIVATE_KEY=0x...
export SEPOLIA_RPC_URL=https://...
export ETHERSCAN_API_KEY=...
```

Lalu jalankan:

```bash
forge script script/Deploy.s.sol \
    --rpc-url $SEPOLIA_RPC_URL \
    --private-key $PRIVATE_KEY \
    --broadcast --verify
```

---

## Future Improvements

* Platform fee
* NFT reward untuk donatur
* Campaign image menggunakan IPFS
* Voting penggunaan dana
* Milestone funding (partial withdrawal bertahap)
* Frontend menggunakan React / Next.js

---

## Conclusion

Smart contract ini merupakan implementasi Crowdfunding berbasis blockchain yang aman dan transparan, dengan security checklist (reentrancy, access control, checks-effects-interactions, gas griefing) sudah diterapkan dan diverifikasi lewat test suite Foundry (happy path, access control, edge case, dan fuzz testing).
