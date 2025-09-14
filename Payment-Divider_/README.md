# Payment Splitter Smart Contract

A robust and security-enhanced smart contract for splitting payments among multiple recipients on the Stacks blockchain. This contract supports both STX and fungible token distributions with comprehensive access controls and safety mechanisms.

## Features

- **Multi-recipient payment splitting** based on configurable shares
- **STX and fungible token support** with token whitelisting
- **Enhanced security measures** including pause functionality and recipient limits
- **Safe arithmetic operations** to prevent overflow attacks
- **Emergency controls** for contract owner
- **Comprehensive validation** for all inputs and operations

## Contract Architecture

### Constants

- `MAX_SHARES`: Maximum shares per recipient (1,000,000)
- `MAX_RECIPIENTS`: Maximum number of recipients (100)
- Various error codes for different failure scenarios

### Data Structures

#### Recipients Map
```clarity
{
  shares: uint,     // Number of shares allocated
  released: uint,   // Amount already released to recipient
  active: bool      // Whether recipient is active
}
```

#### State Variables
- `contract-paused`: Emergency pause state
- `total-shares`: Sum of all recipient shares
- `total-released`: Total amount released from contract
- `recipient-count`: Current number of recipients

## Core Functions

### Owner-Only Functions

#### `add-recipient (recipient principal) (shares uint)`
Adds a new payment recipient with specified shares.

**Parameters:**
- `recipient`: Principal address of the recipient
- `shares`: Number of shares to allocate (1 to 1,000,000)

**Validations:**
- Only contract owner can call
- Contract must not be paused
- Recipient must be valid and not already exist
- Shares must be within valid range
- Must not exceed maximum recipient limit

#### `update-recipient-shares (recipient principal) (new-shares uint)`
Updates the share allocation for an existing recipient.

**Parameters:**
- `recipient`: Principal address of the recipient
- `new-shares`: New share amount (1 to 1,000,000)

#### `remove-recipient (recipient principal)`
Removes a recipient from the payment splitting contract.

**Parameters:**
- `recipient`: Principal address of the recipient to remove

**Note:** Automatically releases any pending payments before removal.

#### `add-approved-token (token principal)`
Adds a fungible token contract to the approved whitelist.

**Parameters:**
- `token`: Principal address of the token contract

#### `remove-approved-token (token principal)`
Removes a fungible token from the approved whitelist.

#### `set-paused (paused bool)`
Pauses or unpauses the contract operations.

#### `emergency-withdraw (amount uint)`
Emergency withdrawal function for contract owner.

### Public Functions

#### `release-payment (recipient principal)`
Releases pending STX payment to a specific recipient.

**Returns:** Amount released

#### `release-token-payment (token-contract <ft-trait>) (recipient principal)`
Releases pending token payment to a specific recipient.

**Parameters:**
- `token-contract`: Token contract implementing the ft-trait
- `recipient`: Principal address of the recipient

#### `release-all-payments ()`
Releases pending STX payments to all eligible recipients.

#### `receive-payment ()`
Allows the contract to receive STX payments.

### Read-Only Functions

#### `get-recipient-info (recipient principal)`
Returns recipient information including shares, released amount, and active status.

#### `get-pending-payment (recipient principal)`
Calculates pending STX payment for a specific recipient.

#### `get-pending-token-payment (token principal) (recipient principal)`
Calculates pending token payment for a specific recipient.

#### `get-contract-info ()`
Returns comprehensive contract state information:
```clarity
{
  total-shares: uint,
  total-released: uint,
  recipient-count: uint,
  contract-balance: uint,
  is-paused: bool,
  owner: principal
}
```

#### `get-total-shares ()`
Returns the total number of shares across all recipients.

#### `get-contract-balance ()`
Returns current STX balance of the contract.

#### `is-paused ()`
Returns whether the contract is currently paused.

#### `is-token-approved (token principal)`
Checks if a token is approved for distribution.

## Security Features

### Access Control
- Owner-only functions protected by `CONTRACT_OWNER` validation
- Recipient validation prevents invalid addresses
- Token whitelisting for approved fungible tokens

### Safety Mechanisms
- Pause functionality for emergency situations
- Maximum limits on recipients and shares
- Safe arithmetic operations preventing overflow
- Comprehensive input validation

### Error Handling
The contract includes detailed error codes:
- `ERR_OWNER_ONLY` (100): Unauthorized access
- `ERR_INVALID_RECIPIENT` (101): Invalid recipient address
- `ERR_INVALID_SHARE` (102): Invalid share amount
- `ERR_RECIPIENT_EXISTS` (103): Recipient already exists
- `ERR_RECIPIENT_NOT_FOUND` (104): Recipient not found
- `ERR_NO_PAYMENT_DUE` (105): No payment available
- `ERR_INSUFFICIENT_BALANCE` (106): Insufficient contract balance
- `ERR_CONTRACT_PAUSED` (109): Contract is paused
- `ERR_INVALID_TOKEN` (110): Token not approved

### Basic Setup
```clarity
;; Add recipients with different share allocations
(contract-call? .payment-splitter add-recipient 'SP1... u300)
(contract-call? .payment-splitter add-recipient 'SP2... u200)
(contract-call? .payment-splitter add-recipient 'SP3... u500)
;; Total shares: 1000
```

### Payment Distribution
```clarity
;; Release payment to specific recipient
(contract-call? .payment-splitter release-payment 'SP1...)

;; Release payments to all recipients
(contract-call? .payment-splitter release-all-payments)
```

### Token Management
```clarity
;; Approve a fungible token for distribution
(contract-call? .payment-splitter add-approved-token .my-token)

;; Release token payment
(contract-call? .payment-splitter release-token-payment .my-token 'SP1...)
```
## Best Practices

- Always verify recipient addresses before adding them
- Regularly audit share distributions to ensure fairness
- Use the pause functionality during maintenance or emergencies
- Monitor contract balance and ensure sufficient funds for distributions
- Keep approved token list updated and secure