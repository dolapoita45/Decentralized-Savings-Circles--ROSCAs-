# 🔄 Decentralized Savings Circles (ROSCAs)

A trustless implementation of Rotating Savings and Credit Associations (ROSCAs) on the Stacks blockchain. Enable community-driven savings groups with automated payouts and token rewards! 💰

## 🌟 Features

- 🏗️ **Create Savings Circles**: Set contribution amounts, member limits, and cycle durations
- 👥 **Join Communities**: Participate in existing savings circles
- 💸 **Automated Contributions**: Make periodic contributions with STX
- 🎯 **Fair Payouts**: Rotating payout system ensures everyone gets their turn
- 🪙 **Token Rewards**: Earn ROSCA tokens for participation and contributions
- 📊 **Transparent Tracking**: View circle status, contributions, and member information

## 🚀 How It Works

1. **Circle Creation**: A creator sets up a savings circle with specific parameters
2. **Member Joining**: Community members join the circle (up to the maximum limit)
3. **Contribution Phase**: All members contribute the agreed amount each cycle
4. **Payout Distribution**: One member receives the entire pool each cycle in rotating order
5. **Token Rewards**: Participants earn ROSCA tokens for engagement

## 📋 Contract Functions

### Public Functions

- `create-circle(contribution-amount, max-members, cycle-duration)` - Create a new savings circle
- `join-circle(circle-id)` - Join an existing circle
- `contribute(circle-id)` - Make your contribution for the current cycle
- `claim-payout(circle-id)` - Claim your payout when it's your turn
- `set-reward-rate(new-rate)` - Update token reward rate (owner only)

### Read-Only Functions

- `get-circle(circle-id)` - Get circle information
- `get-member-info(circle-id, member)` - Get member details
- `get-contribution-status(circle-id, cycle, member)` - Check contribution status
- `get-current-cycle(circle-id)` - Get the current cycle number
- `get-rosca-balance(account)` - Check ROSCA token balance

## 🛠️ Usage Examples

### Creating a Circle
```clarity
(contract-call? .decentralized-savings-circles create-circle u1000000 u5 u144)
```
Creates a circle with 1 STX contribution, 5 max members, 144 block cycle duration

### Joining a Circle
```clarity
(contract-call? .decentralized-savings-circles join-circle u1)
```

### Making a Contribution
```clarity
(contract-call? .decentralized-savings-circles contribute u1)
```

### Claiming Your Payout
```clarity
(contract-call? .decentralized-savings-circles claim-payout u1)
```

## 🎮 Getting Started

1. Deploy the contract to your Stacks network
2. Create or join a savings circle
3. Make regular contributions when cycles begin
4. Claim your payout when it's your turn
5. Earn ROSCA tokens for participation! 🎉

## 🔒 Security Features

- ✅ Member verification and authorization checks
- ✅ Contribution amount validation
- ✅ Payout turn verification
- ✅ Double-spending prevention
- ✅ Circle capacity limits

## 💡 Benefits

- 🤝 **Community Building**: Foster financial cooperation
- 🔐 **Trustless**: No central authority needed
- 💎 **Incentivized**: Earn tokens for participation
- 📈 **Transparent**: All transactions on-chain
- 🌍 **Accessible**: Global participation possible

Start building stronger financial communities today! 🚀✨
```

## Git Commit Message

```
feat: implement decentralized savings circles (ROSCAs) with token rewards
```

## GitHub Pull Request Title

```
🔄 Add Decentralized Savings Circles (ROSCAs) Smart Contract with Token Rewards
```

## GitHub Pull Request Description

```markdown
## 🔄 Decentralized Savings Circles Implementation

This PR introduces a complete smart contract implementation for Rotating Savings and Credit Associations (ROSCAs) on Stacks blockchain.

### ✨ What's Added

- **Core ROSCA Functionality**: Create and manage community savings circles
- **Trustless Operations**: Automated contribution tracking and payout distribution
- **Token Incentives**: ROSCA token rewards for participation and contributions
- **Member Management**: Join circles, track positions, and manage memberships
- **Cycle Management**: Automated rotation system for fair payout distribution

### 🎯 Key Features

- Circle creation with customizable parameters (contribution amount, member limit, cycle duration)
- Secure member joining and contribution tracking
- Rotating payout system ensuring fair distribution
- Token reward mechanism to incentivize participation
- Comprehensive read-only functions for transparency

### 🔒 Security Measures

- Authorization checks for all critical operations
- Contribution validation and double-
