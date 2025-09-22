# Freelance Gig Agreement Smart Contract

A comprehensive smart contract platform for managing freelance work agreements on the Stacks blockchain, featuring escrow payments, milestone-based deliverables, dispute resolution, and user reputation systems.

## Overview

This smart contract facilitates secure freelance transactions by providing an escrow-based payment system with milestone tracking, dispute resolution mechanisms, and a comprehensive rating system for both clients and freelancers.

## Key Features

- **Escrow-based Payments**: Secure fund holding until work completion
- **Milestone System**: Break down projects into manageable deliverables
- **Dispute Resolution**: Authorized third-party arbitration system
- **User Reputation**: Rating and statistics tracking for all participants
- **Platform Fees**: Configurable fee structure for platform sustainability
- **Multi-party Validation**: Client approval required for milestone completion

## Contract Architecture

### Core Data Structures

- **Gigs**: Main contract agreements between clients and freelancers
- **Milestones**: Individual deliverables within gigs
- **User Stats**: Performance and reputation metrics
- **Disputes**: Conflict resolution tracking
- **Ratings**: Peer evaluation system

### Status Types

**Gig Status:**
- `status-created` (0): Gig created, awaiting freelancer acceptance
- `status-active` (1): Work in progress
- `status-completed` (2): Successfully finished
- `status-cancelled` (3): Cancelled before completion
- `status-disputed` (4): Under dispute resolution

**Milestone Status:**
- `milestone-pending` (0): Awaiting freelancer submission
- `milestone-submitted` (1): Delivered, awaiting client review
- `milestone-approved` (2): Accepted and paid
- `milestone-rejected` (3): Rejected, requires revision

## Function Reference

### Core Gig Management

#### `create-gig`
```clarity
(create-gig freelancer title description total-amount deadline)
```
Creates a new gig with specified parameters. Funds are immediately escrowed.

**Parameters:**
- `freelancer`: Principal address of the freelancer
- `title`: Gig title (max 100 characters)
- `description`: Detailed description (max 500 characters)
- `total-amount`: Total payment in microSTX
- `deadline`: Block height deadline

**Returns:** Gig ID

#### `accept-gig`
```clarity
(accept-gig gig-id)
```
Freelancer accepts the gig, changing status to active.

#### `complete-gig`
```clarity
(complete-gig gig-id)
```
Client marks gig as complete, releasing remaining escrow funds.

#### `cancel-gig`
```clarity
(cancel-gig gig-id)
```
Cancels gig and refunds escrowed funds to client. Only available before freelancer acceptance or by contract owner.

### Milestone Management

#### `add-milestone`
```clarity
(add-milestone gig-id description amount)
```
Adds a milestone to an existing gig.

**Parameters:**
- `gig-id`: Target gig identifier
- `description`: Milestone description (max 200 characters)
- `amount`: Payment amount for this milestone

**Limitations:** Maximum 20 milestones per gig

#### `submit-milestone`
```clarity
(submit-milestone milestone-id deliverable-url)
```
Freelancer submits completed milestone with deliverable link.

#### `approve-milestone`
```clarity
(approve-milestone milestone-id)
```
Client approves milestone, triggering automatic payment release minus platform fee.

#### `reject-milestone`
```clarity
(reject-milestone milestone-id reason)
```
Client rejects milestone with specified reason.

### Dispute Resolution

#### `raise-dispute`
```clarity
(raise-dispute gig-id reason proposed-resolution)
```
Either party can raise a dispute during active gigs. Requires dispute fee payment.

**Parameters:**
- `gig-id`: Disputed gig identifier
- `reason`: Dispute justification (max 300 characters)
- `proposed-resolution`: Suggested solution (max 300 characters)

#### `resolve-dispute`
```clarity
(resolve-dispute gig-id client-refund-percentage resolution)
```
Authorized resolvers can settle disputes by allocating escrow funds.

**Parameters:**
- `client-refund-percentage`: Percentage (0-100) refunded to client
- `resolution`: Resolution explanation (max 300 characters)

### Rating System

#### `rate-user`
```clarity
(rate-user gig-id user rating comment)
```
Rate counterpart after gig completion.

**Parameters:**
- `user`: Principal being rated
- `rating`: Score from 1-5
- `comment`: Optional feedback (max 300 characters)

### Administrative Functions

#### `add-resolver` / `remove-resolver`
```clarity
(add-resolver resolver)
(remove-resolver resolver)
```
Contract owner can manage authorized dispute resolvers.

#### `set-platform-fee`
```clarity
(set-platform-fee new-fee)
```
Updates platform fee percentage (max 10%, expressed in basis points).

#### `set-dispute-fee`
```clarity
(set-dispute-fee new-fee)
```
Updates dispute filing fee (max 100 STX).

### Read-Only Functions

- `get-gig` - Retrieve gig details
- `get-milestone` - Get milestone information
- `get-gig-milestones` - List all milestones for a gig
- `get-user-stats` - User performance statistics
- `get-user-reputation` - Calculated reputation score
- `get-dispute` - Dispute details
- `get-rating` - Specific rating information
- `is-authorized-resolver` - Check resolver authorization
- `get-platform-fee-percentage` - Current platform fee
- `get-dispute-fee` - Current dispute fee
- `get-contract-balance` - Contract STX balance

## Configuration

### Default Settings

- **Platform Fee**: 2.5% (250 basis points)
- **Dispute Fee**: 1 STX (1,000,000 microSTX)
- **Max Dispute Time**: 1 week (1,008 blocks)
- **Maximum Milestones**: 20 per gig

### Error Codes

- `u100`: Owner-only function
- `u101`: Resource not found
- `u102`: Unauthorized access
- `u103`: Invalid amount
- `u104`: Resource already exists
- `u105`: Invalid status for operation
- `u106`: Insufficient funds
- `u107`: Already completed
- `u108`: Milestone not found
- `u109`: Dispute already active
- `u110`: Invalid rating (must be 1-5)
- `u111`: Deadline has passed
- `u112`: Invalid milestone operation
- `u113`: Empty string not allowed
- `u114`: Invalid principal address

### Dispute Process

1. Either party calls `raise-dispute` (requires fee)
2. Authorized resolver reviews case
3. Resolver calls `resolve-dispute` with fund allocation
4. Escrow distributed according to resolution

## Security Features

- **Escrow Protection**: Funds locked until completion or dispute resolution
- **Multi-signature Approval**: Client must approve all milestone payments
- **Authorized Resolvers**: Only approved addresses can resolve disputes
- **Input Validation**: Comprehensive parameter checking
- **Access Control**: Function-level permission enforcement

## Integration Guide

### Prerequisites

- Stacks wallet with STX balance
- Understanding of Clarity smart contract interactions
- Access to Stacks blockchain (mainnet/testnet)

## Best Practices

### For Clients

- Define clear milestones before gig acceptance
- Review deliverables promptly to maintain workflow
- Provide constructive feedback on rejections
- Rate freelancers fairly after completion

### For Freelancers

- Carefully review gig requirements before acceptance
- Submit high-quality deliverables with proper documentation
- Communicate proactively about potential delays
- Maintain professional standards throughout engagement

### For Platform Operators

- Monitor dispute patterns for platform improvements
- Regularly review resolver performance
- Adjust fees based on network conditions and platform needs
- Implement comprehensive user verification processes
