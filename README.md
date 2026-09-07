# 🚀 CrowdFunding Smart Contract (Foundry Framework)

A decentralized, security-focused Crowdfunding Smart Contract written in **Solidity (`^0.8.27`)** and managed using the **Foundry** development framework.

This project enables creators to launch fundraising campaigns with set financial goals and deadlines, while allowing contributors to pledge funds safely with automated refund mechanisms upon goal failure or early cancellation.

---

## 🏗️ Architecture & Features

- **Campaign Creation**: Anyone can initialize a campaign specifying a title, detailed description, target funding goal (in Wei/ETH), and campaign duration.
- **Contribution Logic**: Users can pledge ETH to active campaigns. Includes guardrails preventing creators from contributing to their own campaigns.
- **Checks-Effects-Interactions (CEI)**: Robust state updates executed prior to external Ether transfers to resist reentrancy vectors.
- **Reentrancy Defense**: Reinforced with a explicit custom `noReentrant` modifier as defense-in-depth for sensitive settlement operations (`closeCampaign`, `refund`).
- **Flexible Settlement**:
  - **Successful Campaign**: The creator claims total pooled funds upon meeting or exceeding the goal after the deadline.
  - **Failed/Cancelled Campaign**: Contributors can claim 100% automated refunds if goals are unmet post-deadline or if the campaign was cancelled early.

---

## 📂 Project Structure

```text
crowdfunding-foundry/
├── lib/
│   └── forge-std/         # Standard Foundry test and scripting library
├── script/
│   └── Deploy.s.sol       # Deployment script using vm.startBroadcast
├── src/
│   └── CrowdFunding.sol   # Main Crowdfunding smart contract
├── test/
│   └── CrowdFunding.t.sol # Unit & Integration tests
├── .gitignore             # Configured to exclude sensitive .env keys
├── foundry.toml           # Foundry configuration file
└── README.md              # Project documentation
