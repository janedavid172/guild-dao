
GuildDAO is a decentralized autonomous organization (DAO) designed specifically for gaming guilds and eSports teams. It enables shared ownership, democratic governance, and collective resource management for gaming communities.

## Features

### Core Functionality
- **Member Management**: Join/leave guild, member registration and status tracking
- **Democratic Governance**: Proposal creation, voting mechanisms, and execution
- **Treasury Management**: Collective fund management and resource allocation
- **Reputation System**: Merit-based member ranking and privileges
- **Revenue Sharing**: Automatic distribution of guild earnings

### Key Components
- **Membership System**: Tiered membership with different voting powers
- **Proposal System**: Create and vote on guild decisions
- **Treasury Operations**: Deposit, withdraw, and manage guild funds
- **Reputation Tracking**: Track member contributions and performance
- **Voting Mechanisms**: Weighted voting based on membership tier and reputation

## Smart Contract Architecture

### Main Contract: `guild-dao.clar`
The core contract implements:
- Member registration and management
- Proposal creation and voting
- Treasury operations
- Reputation system
- Revenue distribution

## Getting Started

### Prerequisites
- Clarinet CLI tool
- Stacks blockchain knowledge
- Understanding of Clarity smart contracts

### Installation
1. Clone the repository
2. Install dependencies: `npm install`
3. Run tests: `clarinet test`
4. Check contracts: `clarinet check`

## Usage

### Joining the Guild
Members can join by calling `join-guild` with required stake and credentials.

### Creating Proposals
Guild members can create proposals for:
- Treasury spending decisions
- Member admission/removal
- Guild strategy changes
- Revenue sharing modifications

### Voting Process
- Proposals have a voting period
- Voting power based on membership tier and reputation
- Quorum requirements for proposal validation
- Automatic execution of passed proposals

## Contract Functions

### Public Functions
- `join-guild(stake: uint)`: Join the guild with required stake
- `leave-guild()`: Leave the guild and claim remaining stake
- `create-proposal(description: string, amount: uint)`: Create new proposal
- `vote-on-proposal(proposal-id: uint, support: bool)`: Vote on proposal
- `execute-proposal(proposal-id: uint)`: Execute approved proposal
- `deposit-treasury(amount: uint)`: Deposit funds to guild treasury
- `withdraw-from-treasury(amount: uint)`: Withdraw funds (requires approval)

### Read-Only Functions
- `get-member-info(member: principal)`: Get member details
- `get-proposal-info(proposal-id: uint)`: Get proposal details
- `get-treasury-balance()`: Get current treasury balance
- `get-guild-stats()`: Get overall guild statistics

## Membership Tiers

1. **Recruit** (Tier 1): Basic membership, 1x voting power
2. **Veteran** (Tier 2): Experienced member, 2x voting power  
3. **Elite** (Tier 3): High-performance member, 3x voting power
4. **Legend** (Tier 4): Top-tier member, 4x voting power

## Governance Model

- **Proposal Threshold**: Minimum reputation required to create proposals
- **Voting Period**: 7 days for standard proposals
- **Quorum**: Minimum 30% of active members must vote
- **Execution**: Automatic execution of proposals meeting requirements

## Security Features

- **Stake Requirements**: Members must stake tokens to participate
- **Reputation Decay**: Inactive members lose voting power over time
- **Multi-sig Treasury**: Large withdrawals require multiple approvals
- **Proposal Cooldown**: Limits on proposal creation frequency

## Development

### Running Tests
```bash
clarinet test
```

### Checking Contracts
```bash
clarinet check
```

### Deploying
```bash
clarinet deploy --testnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests and ensure they pass
5. Submit a pull request

## License

This project is licensed under the MIT License.