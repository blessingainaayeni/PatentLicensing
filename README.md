# PatentLicensing

A multi-signature wallet smart contract for patent licensing deals requiring approval from both inventor and licensee. Built on the Stacks blockchain using Clarity.

## Overview

PatentLicensing is a decentralized escrow system that facilitates secure patent licensing agreements between inventors and licensees. The contract ensures that license fees are held in escrow until both parties approve the terms, providing a trustless mechanism for patent monetization.

## Features

- **Multi-Signature Approval**: Requires explicit approval from both inventor and licensee before deal execution
- **Escrow Functionality**: Automatically holds license fees in the contract until all conditions are met
- **Deal Management**: Create, approve, execute, and cancel patent licensing deals
- **Trustless Execution**: Either party can trigger deal execution once both have approved
- **Refund Protection**: Automatic refund mechanism if deals are cancelled before execution
- **Transparent Tracking**: All deal states and funds are publicly queryable
- **Atomic Operations**: Ensures funds are transferred only when all conditions are satisfied

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity 2
- **Epoch**: 2.5
- **Contract Version**: 1.0.0
- **Token**: STX (native Stacks token)

## Contract Architecture

### Data Structures

**Patent Deals Map**
```clarity
{
  patent-id: string-ascii 64,
  inventor: principal,
  licensee: principal,
  license-fee: uint,
  inventor-approved: bool,
  licensee-approved: bool,
  executed: bool,
  cancelled: bool,
  created-at: uint
}
```

**Deal Funds Map**
- Tracks STX held in escrow for each deal (indexed by deal ID)

### Error Codes

| Code | Description |
|------|-------------|
| u100 | ERR-NOT-AUTHORIZED - Caller not authorized for this operation |
| u101 | ERR-DEAL-NOT-FOUND - Deal ID does not exist |
| u102 | ERR-DEAL-ALREADY-EXISTS - Deal already exists (reserved) |
| u103 | ERR-ALREADY-APPROVED - Party has already approved this deal |
| u104 | ERR-NOT-READY-TO-EXECUTE - Deal not ready for execution |
| u105 | ERR-ALREADY-EXECUTED - Deal has already been executed |
| u106 | ERR-TRANSFER-FAILED - STX transfer failed |
| u107 | ERR-DEAL-CANCELLED - Deal has been cancelled |
| u108 | ERR-INSUFFICIENT-BALANCE - Insufficient balance in escrow |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- [Stacks Wallet](https://www.hiro.so/wallet) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd PatentLicensing
```

2. Navigate to the contract directory:
```bash
cd PatentLicensing_contract
```

3. Install dependencies:
```bash
npm install
```

4. Verify installation:
```bash
clarinet check
```

## Usage Examples

### Creating a Patent Licensing Deal

The inventor initiates a deal by calling `create-deal`:

```clarity
(contract-call? .PatentLicensing create-deal
  "US-PATENT-12345678"  ;; patent-id
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM  ;; licensee principal
  u1000000)  ;; license-fee in microSTX (1 STX = 1,000,000 microSTX)
```

**Returns**: `(ok u0)` where `u0` is the deal ID

### Inventor Approval

The inventor approves the deal terms:

```clarity
(contract-call? .PatentLicensing inventor-approve u0)
```

**Returns**: `(ok true)` on success

### Licensee Approval

The licensee approves and deposits the license fee:

```clarity
(contract-call? .PatentLicensing licensee-approve u0)
```

**Note**: This function automatically transfers the license fee from the licensee to the contract escrow.

**Returns**: `(ok true)` on success

### Executing a Deal

Once both parties have approved, either party can execute the deal:

```clarity
(contract-call? .PatentLicensing execute-deal u0)
```

This transfers the escrowed funds to the inventor and marks the deal as executed.

**Returns**: `(ok true)` on success

### Cancelling a Deal

Either party can cancel a deal before both parties have approved:

```clarity
(contract-call? .PatentLicensing cancel-deal u0)
```

**Note**: If the licensee has deposited funds, they will be automatically refunded.

**Returns**: `(ok true)` on success

### Querying Deal Information

**Get deal details**:
```clarity
(contract-call? .PatentLicensing get-deal u0)
```

**Get deal escrow balance**:
```clarity
(contract-call? .PatentLicensing get-deal-funds u0)
```

**Check if deal is ready to execute**:
```clarity
(contract-call? .PatentLicensing is-deal-ready u0)
```

**Get current deal nonce** (total deals created):
```clarity
(contract-call? .PatentLicensing get-deal-nonce)
```

## Contract Functions Documentation

### Public Functions

#### create-deal
```clarity
(define-public (create-deal (patent-id (string-ascii 64)) (licensee principal) (license-fee uint)))
```
Creates a new patent licensing deal. Only callable by the inventor.

**Parameters**:
- `patent-id`: Unique identifier for the patent (max 64 ASCII characters)
- `licensee`: Principal address of the licensee
- `license-fee`: Amount in microSTX for the licensing fee

**Returns**: `(ok deal-id)` or error code

**Constraints**:
- Inventor and licensee must be different principals

---

#### inventor-approve
```clarity
(define-public (inventor-approve (deal-id uint)))
```
Allows the inventor to approve the deal.

**Parameters**:
- `deal-id`: ID of the deal to approve

**Returns**: `(ok true)` or error code

**Constraints**:
- Only callable by the inventor
- Deal must not be cancelled or executed
- Inventor must not have already approved

---

#### licensee-approve
```clarity
(define-public (licensee-approve (deal-id uint)))
```
Allows the licensee to approve the deal and deposit the license fee into escrow.

**Parameters**:
- `deal-id`: ID of the deal to approve

**Returns**: `(ok true)` or error code

**Constraints**:
- Only callable by the licensee
- Deal must not be cancelled or executed
- Licensee must not have already approved
- Licensee must have sufficient STX balance

---

#### execute-deal
```clarity
(define-public (execute-deal (deal-id uint)))
```
Executes the deal by transferring escrowed funds to the inventor.

**Parameters**:
- `deal-id`: ID of the deal to execute

**Returns**: `(ok true)` or error code

**Constraints**:
- Callable by either inventor or licensee
- Both parties must have approved
- Deal must not be cancelled or already executed
- Sufficient funds must be in escrow

---

#### cancel-deal
```clarity
(define-public (cancel-deal (deal-id uint)))
```
Cancels a deal and refunds any escrowed funds to the licensee.

**Parameters**:
- `deal-id`: ID of the deal to cancel

**Returns**: `(ok true)` or error code

**Constraints**:
- Callable by either inventor or licensee
- Cannot cancel if both parties have already approved
- Deal must not be already executed or cancelled

---

### Read-Only Functions

#### get-deal
```clarity
(define-read-only (get-deal (deal-id uint)))
```
Returns the complete deal information.

**Returns**: `(some {deal-data})` or `none`

---

#### get-deal-funds
```clarity
(define-read-only (get-deal-funds (deal-id uint)))
```
Returns the amount of STX held in escrow for a deal.

**Returns**: `uint` (amount in microSTX)

---

#### get-deal-nonce
```clarity
(define-read-only (get-deal-nonce))
```
Returns the current deal nonce (total number of deals created).

**Returns**: `uint`

---

#### is-deal-ready
```clarity
(define-read-only (is-deal-ready (deal-id uint)))
```
Checks if a deal is ready to be executed.

**Returns**: `bool` (true if both parties approved and deal is not executed/cancelled)

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .PatentLicensing get-deal-nonce)
```

3. Run tests:
```bash
clarinet test
```

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply -p testnet
```

3. Verify deployment:
```bash
clarinet deployments check -p testnet
```

### Mainnet Deployment

1. Review and test thoroughly on testnet

2. Configure mainnet settings in `settings/Mainnet.toml`

3. Deploy to mainnet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply -p mainnet
```

4. Verify contract on Stacks Explorer

## Workflow Example

Here's a complete workflow for a patent licensing deal:

1. **Inventor creates deal**:
   - Calls `create-deal` with patent ID, licensee address, and license fee
   - Receives deal ID `u0`

2. **Inventor approves**:
   - Reviews deal terms
   - Calls `inventor-approve` with deal ID `u0`

3. **Licensee reviews and approves**:
   - Queries deal with `get-deal` to review terms
   - Calls `licensee-approve` with deal ID `u0`
   - License fee is automatically transferred to escrow

4. **Deal execution**:
   - Either party calls `execute-deal` with deal ID `u0`
   - Funds are transferred from escrow to inventor
   - Deal is marked as executed

## Security Notes

### Best Practices

- **Verification**: Always verify deal parameters using `get-deal` before approving
- **Balance Check**: Ensure sufficient STX balance before calling `licensee-approve`
- **Deal State**: Check deal state with `is-deal-ready` before attempting execution
- **Principal Validation**: Verify that the licensee and inventor principals are correct before creating deals

### Security Features

- **Access Control**: Functions are restricted to authorized parties only
- **State Validation**: All state transitions are validated to prevent invalid operations
- **Atomic Transfers**: STX transfers are atomic, preventing partial execution
- **No Reentrancy**: Contract design prevents reentrancy attacks
- **Immutable Records**: Deal history is permanently recorded on-chain

### Known Limitations

- **No Dispute Resolution**: Contract does not include arbitration mechanisms
- **Fixed Fee Model**: License fees are fixed at deal creation and cannot be modified
- **Binary Approval**: No partial approval or conditional acceptance mechanisms
- **No Timelock**: Deals do not have expiration dates or time-based constraints
- **Single Payment**: Only supports one-time payment, not recurring licensing fees

### Audit Recommendations

Before mainnet deployment, consider:

1. **Professional Audit**: Engage a Clarity smart contract auditor
2. **Formal Verification**: Use Clarinet's analysis tools to verify contract properties
3. **Testnet Testing**: Thoroughly test all workflows on testnet with real users
4. **Edge Case Testing**: Test boundary conditions and error scenarios
5. **Gas Optimization**: Review transaction costs for all operations

## Testing

### Running Tests

```bash
clarinet test
```

### Manual Testing Checklist

- [ ] Create deal with valid parameters
- [ ] Attempt to create deal with inventor as licensee (should fail)
- [ ] Inventor approval flow
- [ ] Licensee approval with sufficient balance
- [ ] Licensee approval with insufficient balance (should fail)
- [ ] Execute deal after both approvals
- [ ] Attempt to execute deal without approvals (should fail)
- [ ] Cancel deal before both approvals
- [ ] Attempt to cancel deal after both approvals (should fail)
- [ ] Verify funds are refunded on cancellation
- [ ] Query all read-only functions
- [ ] Test error conditions for all functions

## Contributing

Contributions are welcome. Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request with a clear description

## License

This project is licensed under the MIT License. See LICENSE file for details.

## Support

For questions, issues, or feature requests, please open an issue on the project repository.

## Disclaimer

This smart contract is provided as-is without warranties. Users should conduct their own security audits and testing before deploying to mainnet. The authors are not responsible for any losses incurred through the use of this contract.
