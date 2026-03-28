# Crowdfunding Smart Contract

## Overview

Crowdfunding Smart Contract adalah smart contract berbasis Ethereum yang memungkinkan pengguna untuk membuat kampanye penggalangan dana (crowdfunding), menerima donasi dari pengguna lain, dan mengelola dana berdasarkan apakah target dana tercapai atau tidak.

Smart contract ini dibuat menggunakan Solidity dan dirancang dengan mempertimbangkan keamanan, transparansi, dan efisiensi, termasuk perlindungan terhadap serangan reentrancy.

---

## Features

Fitur utama dari smart contract ini:

* Membuat campaign crowdfunding
* Donasi ke campaign
* Campaign memiliki target dana dan deadline
* Jika target tercapai → creator bisa menerima dana
* Jika target tidak tercapai → donatur bisa refund
* Creator bisa membatalkan campaign
* Proteksi Reentrancy Attack
* Event logging untuk semua aktivitas penting

---

## Smart Contract Structure

### Struct: Campaign

Struct ini menyimpan semua data campaign.

```solidity
struct Campaign {
    address payable creator;
    string title;
    string description;
    uint256 targetAmount;
    uint256 collectedAmount;
    uint256 deadline;
    bool isActive;
}
```

Penjelasan:

* `creator` → alamat pembuat campaign
* `title` → judul campaign
* `description` → deskripsi campaign
* `targetAmount` → target dana yang ingin dicapai (dalam wei)
* `collectedAmount` → jumlah dana yang sudah terkumpul
* `deadline` → batas waktu campaign (timestamp)
* `isActive` → status campaign masih aktif atau tidak

---

### Mapping

```solidity
mapping(uint256 => Campaign) public campaigns;
```

Menyimpan semua campaign berdasarkan `campaignId`.

```solidity
mapping(uint256 => mapping(address => uint256)) public contributions;
```

Menyimpan jumlah donasi setiap address ke setiap campaign.

Contoh:

* contributions[1][0xABC] = 2 ETH → artinya address tersebut donasi 2 ETH ke campaign 1.

---

### Reentrancy Guard

```solidity
bool private locked;
```

Digunakan untuk mencegah serangan **Reentrancy Attack**, yaitu serangan ketika hacker mencoba menarik dana berkali-kali sebelum transaksi selesai.

Modifier:

```solidity
modifier noReentrant() {
    require(!locked, "Reentrancy attack!");
    locked = true;
    _;
    locked = false;
}
```

---

### Modifier onlyCreator

```solidity
modifier onlyCreator(uint256 _campaignId) {
    require(msg.sender == campaigns[_campaignId].creator, "Not campaign creator");
    _;
}
```

Modifier ini memastikan bahwa hanya pembuat campaign yang bisa menutup atau membatalkan campaign.

---

## Functions

### 1. createCampaign()

Fungsi untuk membuat campaign baru.

```solidity
function createCampaign(
    string memory _title,
    string memory _description,
    uint256 _targetAmount,
    uint256 _durationInDays
) external
```

Penjelasan:

* User membuat campaign
* Menentukan target dana
* Menentukan durasi campaign (dalam hari)
* Deadline akan dihitung otomatis dari `block.timestamp`
* Campaign akan disimpan ke mapping `campaigns`
* Event `CampaignCreated` akan dipanggil

---

### 2. contribute()

Fungsi untuk berdonasi ke campaign.

```solidity
function contribute(uint256 _campaignId) external payable
```

Syarat:

* Campaign harus aktif
* Belum melewati deadline
* Harus mengirim ETH

Yang terjadi:

* Dana ditambahkan ke `collectedAmount`
* Donasi disimpan di mapping `contributions`
* Event `ContributionMade` dipanggil

---

### 3. closeCampaign()

Fungsi untuk menutup campaign setelah deadline.

```solidity
function closeCampaign(uint256 _campaignId) external onlyCreator(_campaignId) noReentrant
```

Hanya creator yang bisa menutup campaign.

Logika:

* Jika dana terkumpul >= target → dana dikirim ke creator
* Jika dana < target → campaign dianggap gagal dan donatur bisa refund
* Campaign akan dinonaktifkan
* Event `CampaignClosed` dipanggil

---

### 4. refund()

Fungsi untuk mengambil kembali dana jika campaign gagal.

```solidity
function refund(uint256 _campaignId) external noReentrant
```

Syarat:

* Campaign sudah berakhir
* Target tidak tercapai
* User pernah donasi

Yang terjadi:

* Dana donatur dikirim kembali
* Saldo donasi di mapping di-reset ke 0
* Event `RefundIssued` dipanggil

---

### 5. cancelCampaign()

Fungsi untuk membatalkan campaign oleh creator.

```solidity
function cancelCampaign(uint256 _campaignId) external onlyCreator(_campaignId)
```

Yang terjadi:

* Campaign dinonaktifkan
* Donatur bisa melakukan refund
* Event `CampaignCancelled` dipanggil

---

### 6. getCampaignDetails()

Fungsi untuk melihat detail campaign.

```solidity
function getCampaignDetails(uint256 _campaignId) external view returns (...)
```

Mengembalikan:

* Creator
* Title
* Description
* Target Amount
* Collected Amount
* Deadline
* Status Campaign

---

## Events

Events digunakan untuk logging aktivitas di blockchain.

| Event             | Fungsi                   |
| ----------------- | ------------------------ |
| CampaignCreated   | Saat campaign dibuat     |
| ContributionMade  | Saat ada donasi          |
| CampaignClosed    | Saat campaign ditutup    |
| RefundIssued      | Saat refund dilakukan    |
| CampaignCancelled | Saat campaign dibatalkan |

---

## Workflow

Alur penggunaan smart contract:

1. Creator membuat campaign → `createCampaign()`
2. Donatur mengirim ETH → `contribute()`
3. Setelah deadline:

   * Jika target tercapai → `closeCampaign()` → creator menerima dana
   * Jika target tidak tercapai → donatur melakukan `refund()`
4. Creator juga bisa membatalkan campaign → `cancelCampaign()`

---

## Security Features

Smart contract ini memiliki beberapa fitur keamanan:

* Reentrancy Guard
* Access Control (onlyCreator)
* Refund protection
* Reset balance sebelum transfer
* Menggunakan `call()` bukan `transfer()`

---

## Future Improvements

Beberapa fitur yang bisa ditambahkan di masa depan:

* Platform fee
* NFT reward untuk donatur
* Campaign image menggunakan IPFS
* Voting penggunaan dana
* Milestone funding
* Frontend menggunakan React / Next.js
* Deploy ke Sepolia Testnet

---

## Conclusion

Smart contract ini merupakan implementasi Crowdfunding berbasis blockchain yang aman dan transparan, dimana:

* Creator dapat membuat campaign
* User dapat berdonasi
* Dana hanya diberikan jika target tercapai
* Jika gagal, dana dapat dikembalikan ke donatur
* Memiliki sistem keamanan untuk mencegah exploit

Smart contract ini cocok digunakan sebagai project portfolio Web3 Developer karena mencakup:

* Struct
* Mapping
* Events
* Modifiers
* Payable functions
* Security (Reentrancy Guard)
* Access Control
* Fund management

---
