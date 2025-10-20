# ChancePool Protocol

## Overview

ChancePool is a decentralized probabilistic distribution protocol built on the Stacks blockchain that enables transparent, verifiable asset allocation through stake-based participation mechanisms. The protocol implements cryptographically-secure recipient selection algorithms and automated disbursement systems for fair distribution of pooled resources.

## Core Concepts

### Distribution Epochs
ChancePool operates in discrete time-bound cycles called **epochs**. Each epoch represents an independent distribution round with configurable parameters including:
- Stake acquisition pricing
- Epoch duration (block height-based)
- Early exit windows
- Recipient capacity
- Protocol fee structure

### Stake Mechanism
Participants acquire **distribution stakes** during active epochs by committing STX tokens at the configured stake price. Each stake represents a probabilistic claim on potential allocation from the pool.

### Probabilistic Allocation
At epoch conclusion, the protocol deterministically selects beneficiaries using entropy-based selection algorithms that ensure:
- Verifiable randomness through block-derived entropy
- Proportional representation based on stake holdings
- Transparent selection criteria
- Immutable outcome recording

## Key Features

###  Trustless Architecture
- Smart contract-enforced rules eliminate intermediary risk
- On-chain verification of all operations
- Immutable allocation history

###  Comprehensive Analytics
- Lifetime stakeholder metrics tracking
- Per-epoch engagement statistics
- Efficiency ratio calculations
- Historical performance data

###  Flexible Configuration
- Adjustable stake pricing per epoch
- Variable recipient capacity (1-10 beneficiaries)
- Configurable protocol fees (0-20%)
- Customizable epoch duration

###  Early Exit Mechanism
- Stake redemption within designated exit windows
- Full refund of uncommitted stakes
- Flexible participation management

###  Automated Disbursement
- Batch allocation distribution
- Individual claim mechanisms
- Guaranteed payment execution

## Technical Specifications

### Contract Functions

#### Administrative Functions
- `initialize-distribution-epoch`: Configure and launch new epochs
- `finalize-distribution-epoch`: Close epochs and calculate distributions
- `determine-allocation-recipients`: Execute beneficiary selection
- `disburse-all-allocations`: Automated batch disbursement

#### Participant Functions
- `acquire-distribution-stake`: Purchase stakes during active epochs
- `redeem-distribution-stakes`: Early exit stake redemption
- `claim-allocation-distribution`: Individual allocation claiming

#### Query Functions
- `get-stake-price`: Current stake acquisition cost
- `get-pool-balance`: Total accumulated pool value
- `get-stakeholder-position-count`: Individual stake holdings
- `get-epoch-chronicle`: Historical epoch data
- `get-stakeholder-aggregate-stats`: Lifetime participation metrics
- `calculate-stakeholder-efficiency-ratio`: ROI calculation

## Usage Examples

### Launching an Epoch
```clarity
(contract-call? .chancepool initialize-distribution-epoch
  u144          ;; 24-hour duration (approx)
  u72           ;; 12-hour early exit window
  u1000000      ;; 1 STX per stake
  u5            ;; 5 beneficiaries
  u5)           ;; 5% protocol fee
```

### Acquiring Stakes
```clarity
(contract-call? .chancepool acquire-distribution-stake)
```

### Claiming Allocation
```clarity
(contract-call? .chancepool claim-allocation-distribution u0)
```

## Security Considerations

- **Coordinator Authority**: Protocol coordinator holds privileged access for epoch management
- **Entropy Source**: Beneficiary selection depends on coordinator-provided entropy
- **Block Height Dependencies**: Timing relies on Stacks block production
- **Stake Finality**: Stakes become non-refundable after early exit window

## Protocol Economics

### Fee Structure
Protocol fees (default 5%, maximum 20%) are collected from each epoch's pool and transferred to the protocol coordinator upon finalization.

### Distribution Calculation
```
Distributable Pool = Total Pool - Protocol Fee
Per-Recipient Allocation = Distributable Pool ÷ Recipient Capacity
```

### Efficiency Ratio
```
Stakeholder Efficiency = (Total Distributions ÷ Total Expenditure) × 100
```

## Development

### Prerequisites
- Clarity CLI tools
- Stacks blockchain node or testnet access
- STX tokens for testing



## Roadmap

- [ ] Multi-token support (SIP-010 tokens)
- [ ] Governance mechanisms for parameter adjustment
- [ ] Enhanced entropy sources (VRF integration)
- [ ] Cross-epoch stake migration
- [ ] Delegation mechanisms
- [ ] Automated epoch scheduling