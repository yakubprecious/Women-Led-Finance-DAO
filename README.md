# Shedao - Women-Led Finance DAO

A decentralized autonomous organization built on Stacks blockchain that provides women with controlled access to community savings through collaborative finance mechanisms.

## Features

- **Member Registration**: Verified women-only membership system
- **Community Savings Pool**: Collective contribution and management
- **Peer-to-Peer Loans**: Member-to-member lending with interest
- **Democratic Governance**: Proposal creation and voting system
- **Savings Goals**: Individual financial target setting
- **Emergency Fund**: Crisis support for members in need
- **Reputation System**: Trust-based scoring for enhanced privileges

## Smart Contract Functions

### Member Management

#### `register-member`
```clarity
(contract-call? .Shedao register-member principal)
```
Registers a verified woman as a DAO member (contract owner only).

#### `get-member-info`
```clarity
(contract-call? .Shedao get-member-info principal)
```
Returns member details including contribution history and reputation score.

### Financial Operations

#### `contribute`
```clarity
(contract-call? .Shedao contribute amount)
```
Add STX tokens to the community savings pool.

#### `request-loan`
```clarity
(contract-call? .Shedao request-loan amount)
```
Borrow from the pool (requires contribution history as collateral).

#### `repay-loan`
```clarity
(contract-call? .Shedao repay-loan)
```
Repay active loan with interest to improve reputation.

### Governance

#### `create-proposal`
```clarity
(contract-call? .Shedao create-proposal proposal-type amount recipient description)
```
Submit proposal for community voting (loan/emergency fund access).

#### `vote-proposal`
```clarity
(contract-call? .Shedao vote-proposal proposal-id vote-yes)
```
Cast vote on active proposals.

#### `execute-proposal`
```clarity
(contract-call? .Shedao execute-proposal proposal-id)
```
Execute approved proposal after voting period ends.

### Savings Features

#### `set-savings-goal`
```clarity
(contract-call? .Shedao set-savings-goal target-amount deadline-blocks)
```
Create personal financial savings target.

#### `contribute-to-goal`
```clarity
(contract-call? .Shedao contribute-to-goal amount)
```
Add funds toward personal savings goal.

### Emergency Support

#### `emergency-withdrawal`
```clarity
(contract-call? .Shedao emergency-withdrawal amount)
```
Access emergency funds (requires high reputation score).

## Usage Example

1. **Register Members**:
   ```bash
   clarinet console
   (contract-call? .Shedao register-member 'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE)
   ```

2. **Make Contributions**:
   ```bash
   (contract-call? .Shedao contribute u1000000)
   ```

3. **Request Loan**:
   ```bash
   (contract-call? .Shedao request-loan u500000)
   ```

4. **Create Proposal**:
   ```bash
   (contract-call? .Shedao create-proposal "loan" u200000 'ST1... "Business startup loan")
   ```

5. **Vote on Proposal**:
   ```bash
   (contract-call? .Shedao vote-proposal u1 true)
   ```

## Configuration

- **Minimum Members**: 5 required for proposal execution
- **Loan Duration**: 144 blocks (~24 hours)
- **Interest Rate**: 10%
- **Voting Period**: 1008 blocks (~1 week)
- **Emergency Fund**: 10% of all contributions

## Development

```bash
# Install dependencies
npm install

# Run tests
npm test

# Deploy locally
clarinet integrate

# Check contract
clarinet check
```

## Security Features

- Member verification system
- Contribution-based loan eligibility
- Reputation scoring for emergency access
- Democratic approval for large withdrawals
- Interest mechanism for sustainable lending

For women's financial empowerment





