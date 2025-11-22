# Health Charity

A smart contract suite for charity operations on the Stacks blockchain, focusing on user privacy, verifiability, and low-friction UX for transparent charitable donations and fund management.

## Overview

Health Charity provides a comprehensive platform for managing charitable operations on-chain, with built-in mechanisms for donation tracking, fund distribution, and transparent accounting. The system ensures donor privacy while maintaining verifiability of fund usage.

## Features

- **Transparent Donations**: All donations tracked on-chain
- **Privacy-Focused**: Donor anonymity options available
- **Verifiable Fund Usage**: Complete audit trail of fund distribution
- **Factory Pattern**: Deploy multiple charity instances easily
- **Registry Management**: Central registry of all charity deployments
- **Multi-Beneficiary Support**: Distribute funds to multiple recipients
- **Milestone-Based Releases**: Conditional fund distribution
- **Donor Governance**: Optional voting on fund usage

## Architecture

Built with modularity and scalability:

- Factory contract for deploying new charity instances
- Registry for tracking all deployments
- Individual charity contracts with customizable rules
- Event logging for complete transparency

## Contracts

### Charity Factory

Factory contract for deploying new charity instances and maintaining the registry:

- Deploy new charity contracts with custom parameters
- Maintain registry of all charity deployments
- Track charity metadata and status
- Owner management and access control
- Version management for upgrades

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet)
- [Node.js](https://nodejs.org/) (v14+)

### Installation

```bash
git clone <repository-url>
cd health-charity
npm install
clarinet check
```

### Running Tests

```bash
npm test
```

## Usage

### Creating a Charity

Deploy a new charity instance with:
- Charity name and description
- Beneficiary addresses
- Funding goals
- Distribution rules

### Making Donations

Donors can contribute by:
- Sending STX to charity address
- Optionally remaining anonymous
- Receiving donation receipts
- Tracking fund usage

### Fund Distribution

Funds are distributed when:
- Milestones are reached
- Governance approves
- Beneficiary requirements met

## Security Considerations

- All fund transfers require authorization
- Multi-signature support for large distributions
- Time-locks for fund releases
- Comprehensive audit logs
- Donor privacy protections

## License

MIT License
