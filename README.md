OffsetDAO is a decentralized insurance protocol designed to protect carbon offset buyers from fraudulent carbon credits. The system allows offset purchasers to insure their investments against verification failures, ensuring confidence in the voluntary carbon market.

## How It Works

### Insurance Pool
- Community members deposit STX tokens into an insurance pool
- Pool providers earn yield from insurance premiums
- Claims are paid from the pooled funds when fraud is verified

### Offset Registration
- Carbon offset buyers register their offset purchases
- Each offset includes project details, quantity, and verification status
- Registration requires payment of an insurance premium

### Claims Process
- Insured parties can file claims if their offsets prove fraudulent
- Claims require evidence submission and voting period
- Approved claims receive compensation from the insurance pool

### Governance
- Token holders vote on claim validity
- Voting power is proportional to pool contribution
- Successful claims trigger automatic payouts

## Key Features

- **Decentralized Verification**: Community-driven fraud detection
- **Risk Pooling**: Shared insurance fund protects all participants
- **Premium-based Model**: Sustainable funding through insurance fees
- **Transparent Claims**: All claims and votes recorded on-chain
- **Automated Payouts**: Smart contract-enforced compensation

## Contract Functions

### Pool Management
- `deposit-to-pool`: Add funds to insurance pool
- `withdraw-from-pool`: Remove funds (subject to lock period)
- `get-pool-balance`: Query total pool funds

### Offset Insurance
- `register-offset`: Insure a carbon offset purchase
- `file-claim`: Submit fraud claim for registered offset
- `vote-on-claim`: Cast vote on pending claim
- `execute-claim`: Process approved claim payout

### Queries
- `get-offset-details`: Retrieve offset registration data
- `get-claim-status`: Check claim voting results
- `get-user-pool-share`: View pool contribution amount

## Technical Specifications

- **Language**: Clarity (Bitcoin L2)
- **Platform**: Stacks Blockchain
- **Testing**: Clarinet CLI
- **Premium Rate**: 3% of offset value
- **Claim Threshold**: 66% approval required
- **Lock Period**: 30 days for pool withdrawals

## Getting Started

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy locally
clarinet integrate
```

## Security Considerations

- Time-locked withdrawals prevent pool drainage
- Multi-signature governance for parameter updates
- Claim voting period prevents rushed decisions
- Premium calculations prevent underfunding

## Use Cases

1. **Corporate Buyers**: Insure large offset portfolio purchases
2. **Retail Investors**: Protect individual offset investments
3. **Verification Agencies**: Stake reputation on offset validity
4. **Pool Providers**: Earn yield from insurance premiums

## Future Enhancements

- Integration with on-chain carbon registries
- Tiered premium rates based on project risk
- Reputation system for offset providers
- Cross-chain offset verification
