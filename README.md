# 🚨 Disaster Relief Distribution System

A Clarity smart contract for automated disaster relief fund distribution on the Stacks blockchain. This system enables transparent, condition-based emergency fund releases when predefined disaster conditions are met.

## 🌟 Features

- 🏛️ **Automated Fund Release**: Releases emergency funds when disaster conditions are verified
- 🔐 **Multi-Validator System**: Requires authorized validators to declare disasters
- 📋 **Beneficiary Registry**: Secure registration system for relief recipients
- 💰 **Claim Tracking**: Prevents double-spending and tracks all distributions
- 🌪️ **Multiple Disaster Types**: Supports floods, earthquakes, hurricanes, and wildfires
- ⚡ **Emergency Controls**: Owner emergency withdrawal capabilities

## 🚀 Quick Start

### Prerequisites
- Clarinet installed
- Stacks wallet for testing

### Installation

```bash
clarinet new disaster-relief-system
cd disaster-relief-system
```

Copy the contract code into `contracts/Disaster-Relief-Distribution-System.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage Guide

### 1. Initialize Contract
```clarity
(contract-call? .Disaster-Relief-Distribution-System initialize-contract)
```

### 2. Add Funds to Contract
```clarity
(contract-call? .Disaster-Relief-Distribution-System add-funds u1000000)
```

### 3. Register as Beneficiary
```clarity
(contract-call? .Disaster-Relief-Distribution-System register-beneficiary)
```

### 4. Authorize Validators
```clarity
(contract-call? .Disaster-Relief-Distribution-System authorize-validator 'ST1VALIDATOR...)
```

### 5. Declare Disaster (Validator/Owner)
```clarity
(contract-call? .Disaster-Relief-Distribution-System declare-disaster 
  "flood" 
  u4 
  "Houston-TX" 
  u500000 
  u10000)
```

### 6. Claim Relief Funds
```clarity
(contract-call? .Disaster-Relief-Distribution-System claim-relief u1 u5000)
```

## 🔍 Read-Only Functions

- `get-contract-balance`: Check total available funds
- `get-disaster-info`: Get disaster details by ID
- `get-beneficiary-info`: Check beneficiary status
- `get-claim-info`: Verify claim details
- `is-validator-authorized`: Check validator authorization
- `check-auto-release-conditions`: Verify auto-release eligibility

## 🛡️ Security Features

- **Owner Controls**: Contract owner has emergency withdrawal rights
- **Validator Authorization**: Only authorized validators can declare disasters
- **Beneficiary Verification**: Recipients must be registered
- **Claim Limits**: Maximum claim amounts per disaster
- **Double-Spend Prevention**: One claim per disaster per beneficiary

## 🌍 Supported Disaster Types

| Type | Min Severity | Auto Release | Required Validators |
|------|-------------|--------------|-------------------|
| Flood | 3 | ✅ | 2 |
| Earthquake | 4 | ✅ | 3 |
| Hurricane | 3 | ✅ | 2 |
| Wildfire | 2 | ❌ | 2 |

## 📊 Error Codes

- `u100`: Unauthorized access
- `u101`: Insufficient funds
- `u102`: Invalid disaster ID
- `u103`: Disaster not active
- `u104`: Already claimed relief
- `u105`: Invalid amount
- `u106`: Disaster already exists
- `u107`: Invalid severity level

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Create a Pull Request

## 📄 License

This project is licensed under the MIT License.

---

Built with ❤️ for disaster relief and humanitarian aid using Stacks blockchain technology.
```

**Git Commit Message:**
```
feat: implement disaster relief distribution smart contract with automated fund release
```

**GitHub Pull Request Title:**
```
🚨 Add Disaster Relief Distribution System Smart Contract
```

**GitHub Pull Request Description:**
```
## Summary
Added a comprehensive disaster relief distribution system smart contract that automatically releases emergency funds when predefined disaster conditions are met.

## Features Added
- ✅ Automated fund release mechanism for disasters (floods, earthquakes, hurricanes, wildfires)
- ✅ Multi-validator authorization system for disaster declarations
- ✅ Beneficiary registration and verification system
- ✅ Claim tracking to prevent double-spending
- ✅ Emergency withdrawal controls for contract owner
- ✅ Configurable disaster conditions and severity thresholds

## Technical Details
- 150+ lines of Clarity code
- Comprehensive error handling with 7 error codes
- Read-only functions for transparency
- Secure fund management with STX transfers
- Block height tracking for timestamps

## Testing
- Contract compiles successfully with Clarinet
- All functions properly handle edge cases
- Security measures implemented for unauthorized access

This contract enables transparent, blockchain-based disaster relief distribution with automated triggers and multi-party validation.
