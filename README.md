# DAO Treasury Management Protocol

A decentralized fund allocation system built on Stacks blockchain for managing DAO treasuries with governance tokens and transparent fund disbursement.

## Overview

This smart contract provides a complete solution for managing a Decentralized Autonomous Organization (DAO) treasury. It implements a governance token system with fund allocation proposals, member management, and transparent disbursement tracking.

## Features

- **Governance Token System**: Native fungible token (governance-shares) for voting and participation
- **Member Management**: Register and remove DAO members with access controls
- **Fund Allocation Proposals**: Submit proposals with beneficiary information and category tracking
- **Disbursement Logging**: Transparent record of all fund transfers with confirmation status
- **Treasury Controls**: Freeze/unfreeze treasury operations when needed
- **SIP-010 Compliant**: Implements standard fungible token trait for interoperability

## Token Details

- **Default Name**: DAOTreasury
- **Default Symbol**: DTM
- **Decimals**: 6
- **Total Supply**: 50,000,000,000,000 (50 trillion base units)
- **Initial Mint**: 25,000,000,000,000 to DAO creator

## Constants

```clarity
DAO_CREATOR: The contract deployer (has admin privileges)
ERR_NO_PERMISSION (u400): Unauthorized action
ERR_EMPTY_TREASURY (u401): Treasury has no funds
ERR_NULL_VALUE (u402): Invalid zero value
ERR_TREASURY_FROZEN (u403): Treasury operations paused
ERR_MEMBER_REGISTERED (u404): Member already exists
ERR_NOT_MEMBER (u405): Address is not a member
ERR_RECIPIENT_INVALID (u406): Invalid recipient address
ERR_ALLOCATION_EXISTS (u407): Allocation already exists
```

## Core Functions

### Read-Only Functions

#### Token Information
- `get-name()` - Returns DAO name
- `get-symbol()` - Returns token symbol
- `get-decimals()` - Returns decimal places
- `get-total-supply()` - Returns total token supply
- `get-token-uri()` - Returns metadata URI

#### Balance & Status
- `get-balance(principal)` - Check token balance of an address
- `is-member(principal)` - Verify if address is registered member
- `treasury-status()` - Check if treasury is open or frozen

#### Data Lookup
- `lookup-allocation(buff, uint)` - Retrieve allocation proposal details
- `lookup-disbursement(buff, uint)` - Retrieve disbursement record

### Public Functions

#### Token Operations
```clarity
(transfer (amount principal principal optional-memo))
```
Transfer governance tokens between addresses. Requires sender authorization.

```clarity
(issue-shares (amount principal))
```
Mint new governance tokens. **DAO_CREATOR only**.

```clarity
(redeem-shares (amount principal))
```
Burn governance tokens. Requires holder or DAO_CREATOR authorization.

#### Member Management
```clarity
(register-member (principal))
```
Add a new DAO member. **DAO_CREATOR only**.

```clarity
(remove-member (principal))
```
Remove a DAO member. **DAO_CREATOR only**.

#### Treasury Management
```clarity
(freeze-treasury)
```
Toggle treasury open/frozen status. **DAO_CREATOR only**.

```clarity
(propose-allocation (amount category beneficiary-data))
```
Submit a fund allocation proposal. Burns tokens from proposer and creates allocation record.

**Parameters:**
- `amount`: Token amount to allocate
- `category`: Allocation category identifier (must be > 0)
- `beneficiary-data`: Up to 64 bytes of beneficiary information

**Returns:** Unique allocation ID (sha256 hash)

```clarity
(execute-disbursement (amount receiver category reference))
```
Execute a fund disbursement. **Members only**. Mints tokens to receiver and logs transaction.

**Parameters:**
- `amount`: Tokens to disburse
- `receiver`: Recipient address
- `category`: Disbursement category
- `reference`: Unique 32-byte transaction reference

#### Metadata
```clarity
(update-info (optional-uri))
```
Update token metadata URI. **DAO_CREATOR only**.

## Data Structures

### fund-allocations Map
```clarity
Key: { allocation-id: (buff 32), category: uint }
Value: {
  proposer: principal,
  beneficiary-info: (buff 64),
  allocation-amount: uint,
  proposal-height: uint,
  disbursed: bool
}
```

### disbursement-log Map
```clarity
Key: { tx-id: (buff 32), category: uint }
Value: {
  receiver: principal,
  amount-sent: uint,
  log-height: uint,
  confirmed: bool
}
```

### dao-members Map
```clarity
Key: principal
Value: bool (membership status)
```

## Events

The contract emits print events for tracking:

**Allocation Proposed:**
```clarity
{
  event: "allocation-proposed",
  alloc-id: (buff 32),
  proposer: principal,
  beneficiary: (buff 64),
  amount: uint,
  category: uint
}
```

**Funds Disbursed:**
```clarity
{
  event: "funds-disbursed",
  tx-id: (buff 32),
  receiver: principal,
  amount: uint,
  category: uint
}
```

## Usage Example

### 1. Register Members
```clarity
(contract-call? .dao-treasury register-member 'SP2...)
```

### 2. Issue Governance Shares
```clarity
(contract-call? .dao-treasury issue-shares u1000000 'SP2...)
```

### 3. Propose Allocation
```clarity
(contract-call? .dao-treasury propose-allocation 
  u500000 
  u1 
  0x626f6e7573207061796d656e74) ;; "bonus payment"
```

### 4. Execute Disbursement
```clarity
(contract-call? .dao-treasury execute-disbursement 
  u500000 
  'SP2... 
  u1 
  0x7478313233...)
```

## Security Considerations

- **Admin Controls**: DAO_CREATOR has significant privileges (minting, member management, treasury freeze)
- **Recipient Validation**: Contract address cannot receive tokens to prevent lockup
- **Duplicate Prevention**: Allocation IDs and transaction references must be unique
- **Member-Only Disbursements**: Only registered members can execute disbursements
- **Treasury Freeze**: Emergency pause mechanism for treasury operations

## Development

### Prerequisites
- Clarity CLI or Clarinet
- Stacks blockchain node (for deployment)

### Testing
Test the contract using Clarinet:
```bash
clarinet test
```

### Deployment
Deploy to Stacks testnet/mainnet:
```bash
clarinet deploy --network testnet
```