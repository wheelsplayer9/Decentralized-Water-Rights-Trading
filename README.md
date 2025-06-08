# 💧 Decentralized Water Rights Trading

A blockchain-based marketplace for tokenizing and trading water usage rights among farmers and agricultural stakeholders.

## 🌟 Features

- 🪙 **Tokenized Water Rights**: Convert water usage rights into tradeable digital tokens
- 🏪 **Decentralized Marketplace**: Create and manage water rights listings
- 💰 **Flexible Pricing**: Set custom prices per unit of water rights
- 🔄 **Secure Transfers**: Safe peer-to-peer trading with built-in validation
- 📊 **Transparent Records**: All transactions recorded on the blockchain

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
git clone <your-repo>
cd water-rights-trading
clarinet check
```

## 📋 Contract Functions

### 🔧 Admin Functions

**Mint Water Rights**
```clarity
(contract-call? .water-rights mint-water-rights 'SP1234... u1000)
```

### 💼 Trading Functions

**Create Listing**
```clarity
(contract-call? .water-rights create-listing u100 u50)
```

**Purchase Water Rights**
```clarity
(contract-call? .water-rights purchase-water-rights u1 u50)
```

**Cancel Listing**
```clarity
(contract-call? .water-rights cancel-listing u1)
```

**Update Listing Price**
```clarity
(contract-call? .water-rights update-listing-price u1 u75)
```

### 🔄 Transfer Functions

**Transfer Water Rights**
```clarity
(contract-call? .water-rights transfer-water-rights u100 tx-sender 'SP5678...)
```

**Batch Transfer**
```clarity
(contract-call? .water-rights batch-transfer 
  (list 
    {recipient: 'SP1111..., amount: u50}
    {recipient: 'SP2222..., amount: u25}
  )
)
```

### 📖 Read-Only Functions

**Check Balance**
```clarity
(contract-call? .water-rights get-water-balance 'SP1234...)
```

**View Listing**
```clarity
(contract-call? .water-rights get-listing u1)
```

**Calculate Purchase Cost**
```clarity
(contract-call? .water-rights calculate-purchase-cost u1 u50)
```

## 🎯 Use Cases

- 🚜 **Farmers**: Trade excess water allocations during different seasons
- 🏢 **Agricultural Cooperatives**: Manage water distribution among members  
- 🌾 **Crop Specialists**: Acquire water rights for high-value crops
- 💧 **Water Managers**: Optimize regional water resource allocation

## 🔒 Security Features

- ✅ Owner-only minting controls
- ✅ Balance validation before transfers
- ✅ Self-transfer prevention
- ✅ Listing ownership verification
- ✅ Payment sufficiency checks

## 🧪 Testing

```bash
clarinet test
```

## 📈 Token Economics

- Water rights are represented as fungible tokens
- Each token represents a unit of water usage rights
- Market-driven pricing through decentralized listings
- No transaction fees (except network costs)

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch
3. Commit your changes
4. Push to the branch
5. Open a Pull Request

## 📄 License

This project is licensed under the MIT License.

## 🆘 Support

For questions and support, please open an issue in the GitHub repository.
```

**Git Commit Message:**
```
feat: implement decentralized water rights trading MVP with tokenization and marketplace
```

**GitHub Pull Request Title:**
```
🚀 Add Decentralized Water Rights Trading MVP
```

**GitHub Pull Request Description:**
```
## Summary
Implements a complete MVP for decentralized water rights trading on Stacks blockchain.

## What's Added
- 💧 Water rights tokenization system using fungible tokens
- 🏪 Decentralized marketplace for creating and managing listings  
- 💰 Flexible pricing mechanism with STX payments
- 🔄 Secure transfer functions with validation
- 📊 Comprehensive read-only functions for data access
- 🛡️ Security controls and error handling

## Key Features
- Mint water rights tokens (admin only)
- Create/cancel/update marketplace listings
- Purchase water rights with STX
- Batch transfer capabilities
- Balance and listing management

## Testing
- All functions include proper error handling
- Input validation for amounts and permissions
- Ready for Clarinet testing framework

This MVP provides the core functionality needed for farmers and agricultural stakeholders to tokenize and trade water usage rights in a decentralized manner.
