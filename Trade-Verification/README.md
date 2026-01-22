# Trade Credit Exchange Platform Smart Contract

A decentralized smart contract platform built on Stacks that enables verified businesses to create, exchange, and settle trade credits in a trustless network environment.

## Overview

The Trade Credit Exchange Platform facilitates B2B credit relationships by providing a blockchain-based system for issuing, transferring, and redeeming trade credits between verified businesses. The platform tracks credit limits, manages expiration dates, maintains bilateral relationship metrics, and enables credit transferability.

## Key Features

### Business Verification
- Administrator-controlled onboarding process
- Verification status tracking with block height timestamps
- Business profile management including company names and trust scores
- Credit limit assignment and updates

### Credit Issuance
- Verified businesses can issue credits to other verified businesses
- Customizable validity periods with standard 180-day expiration
- Maximum single credit amount of 10,000 STX
- Automatic liability tracking for issuers
- Comprehensive credit metadata including memos

### Credit Management
- Credit redemption by authorized recipients
- Partial and full credit transfers to other verified businesses
- Credit cancellation by issuers for unredeemed credits
- Automatic validation of credit status and expiration
- Prevention of self-issued credits

### Relationship Tracking
- Bilateral trading relationship metrics between business pairs
- Historical activity tracking including total credit values
- Partnership reliability scoring system
- Last activity block height recording

### Platform Analytics
- Total credits created and settled
- Sequential credit ID generation
- Platform-wide activity metrics

## Smart Contract Functions

### Read-Only Functions

**fetch-business-profile** (business-principal)
- Returns complete verification profile for a business
- Includes verification status, block height, business name, and trust score

**fetch-credit-information** (credit-id)
- Retrieves full details of a specific credit
- Returns issuer, receiver, amount, expiration, and settlement status

**fetch-business-outstanding-credits** (business-principal)
- Gets current outstanding credit liability for a business

**fetch-credit-limit** (business-principal)
- Retrieves maximum credit issuance capacity

**fetch-trading-partnership-data** (issuer-principal, receiver-principal)
- Returns trading history metrics between two businesses

**fetch-platform-analytics**
- Provides aggregate platform statistics

**is-credit-valid-for-settlement** (credit-id)
- Validates if a credit is active, unredeemed, and not expired

### Public Functions

**onboard-verified-business** (business-principal, company-name, initial-credit-limit)
- Administrator function to register new businesses
- Sets initial credit limits and verification status
- Requires platform administrator authorization

**update-credit-capacity** (business-principal, new-limit-amount)
- Administrator function to modify credit limits
- Validates business verification status
- Enforces maximum limit constraints

**issue-business-credit** (recipient-principal, credit-value, validity-period-blocks, transaction-memo)
- Issues new trade credit from caller to recipient
- Validates credit limits and business verification
- Updates liability tracking and relationship metrics
- Returns new credit ID

**redeem-received-credit** (credit-id)
- Allows credit recipient to settle an outstanding credit
- Validates authorization and credit validity
- Updates issuer liability and settlement status
- Records activity in trading metrics

**transfer-credit-to-business** (credit-id, new-recipient-principal, transfer-amount)
- Transfers credit ownership to another verified business
- Supports partial transfers by splitting credits
- Validates transfer authorization and amount
- Creates new credit record for partial transfers

**cancel-outstanding-credit** (credit-id)
- Allows issuer to cancel unredeemed credits
- Marks credit as settled and returns capacity to issuer
- Validates issuer authorization

## Constants and Limits

- Maximum single credit amount: 10,000 STX (10,000,000,000 micro-STX)
- Standard credit validity: 25,920 blocks (approximately 180 days)
- Business name maximum length: 100 ASCII characters
- Credit memo maximum length: 500 ASCII characters
- Trust score range: 0-100

## Error Codes

- ERR-UNAUTHORIZED-ACCESS (u1001): Caller lacks required authorization
- ERR-INVALID-AMOUNT (u1002): Amount validation failed
- ERR-CREDIT-NOT-FOUND (u1003): Credit ID does not exist
- ERR-INSUFFICIENT-BALANCE (u1004): Insufficient credit balance
- ERR-CREDIT-EXPIRED (u1005): Credit has passed expiration block
- ERR-CREDIT-ALREADY-REDEEMED (u1006): Credit has been settled
- ERR-BUSINESS-NOT-VERIFIED (u1007): Business lacks verification
- ERR-INVALID-EXPIRY (u1008): Invalid expiration period
- ERR-SELF-CREDIT-PROHIBITED (u1009): Cannot issue credits to self
- ERR-CREDIT-LIMIT-EXCEEDED (u1010): Exceeds available credit capacity
- ERR-INVALID-PRINCIPAL (u1011): Invalid principal address
- ERR-INVALID-STRING (u1012): String validation failed
- ERR-INVALID-CREDIT-ID (u1013): Credit ID validation failed

## Security Considerations

- All credit operations require business verification
- Platform administrator has exclusive onboarding privileges
- Credit transfers validate recipient verification status
- Automatic prevention of self-issued credits
- Expiration validation prevents redemption of expired credits
- Credit limits enforce maximum exposure per business

## Use Cases

- Supplier credit extension to trusted buyers
- B2B payment term management
- Trade credit liquidity through transferability
- Credit relationship tracking and analytics
- Decentralized accounts receivable management

## Technical Requirements

- Stacks blockchain
- Clarity smart contract language
- Administrator wallet for platform management
- Verified business principals for participation