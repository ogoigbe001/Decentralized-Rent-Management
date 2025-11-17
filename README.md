# 🏠 Decentralized Rent Management

A smart contract system for managing rental properties, payments, and disputes on the Stacks blockchain.

## ✨ Features

- 🏗️ **Property Registration**: Landlords can register properties with monthly rent and deposit requirements
- 📝 **Rental Agreements**: Create binding smart contract agreements between landlords and tenants  
- 💰 **Automated Rent Payments**: Tenants pay rent directly through the blockchain with automatic receipt generation
- ⏰ **Late Fee Calculation**: Automatic late fees based on payment delays (5% base + daily penalties)
- 🗳️ **DAO Dispute Resolution**: Community voting system for resolving rental disputes
- 📋 **Payment History**: Complete on-chain record of all rent payments and receipts

## 🚀 Usage

### For Landlords

```clarity
;; Register a new property
(contract-call? .decentralized-rent-management register-property 
  "123 Main St, City" 
  u1000000 ;; Monthly rent in microSTX  
  u2000000 ;; Security deposit in microSTX
)

;; Create rental agreement
(contract-call? .decentralized-rent-management create-rental-agreement
  u1 ;; property-id
  'ST1TENANT... ;; tenant principal
  u1000 ;; start date (block height)
  u52560 ;; end date (block height)
)
```

### For Tenants

```clarity
;; Pay security deposit
(contract-call? .decentralized-rent-management pay-deposit u1)

;; Pay monthly rent
(contract-call? .decentralized-rent-management pay-rent u1)
```

### For DAO Members

```clarity
;; Join DAO (costs 1 STX per voting power unit)
(contract-call? .decentralized-rent-management join-dao u5)

;; Vote on disputes
(contract-call? .decentralized-rent-management vote-on-dispute u1 true)
```

## 🔧 Smart Contract Functions

### Public Functions

| Function | Description |
|----------|-------------|
| `register-property` | Register a new rental property |
| `create-rental-agreement` | Create agreement between landlord and tenant |
| `pay-deposit` | Tenant pays security deposit |
| `pay-rent` | Pay monthly rent with automatic late fee calculation |
| `report-dispute` | Report rental disputes for DAO resolution |
| `vote-on-dispute` | DAO members vote on disputes |
| `resolve-dispute` | Finalize dispute resolution |
| `join-dao` | Join DAO with voting power |
| `terminate-rental` | Landlord terminates rental agreement |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-property` | Get property details |
| `get-rental-agreement` | Get rental agreement details |
| `get-payment` | Get specific payment record |
| `get-dispute` | Get dispute details |
| `get-dao-member` | Get DAO member info |

## 🏗️ Development

### Testing

```bash
npm run test              # Run all tests
npm run test:report       # Run with coverage and cost reports
npm run test:watch        # Watch mode for development
```

### Clarinet Commands

```bash
clarinet check            # Validate contract syntax
clarinet console          # Interactive REPL
```

## 💡 How It Works

1. **Property Registration**: Landlords register properties with rent amounts and deposit requirements
2. **Agreement Creation**: Landlords create rental agreements specifying tenant, dates, and terms
3. **Deposit Payment**: Tenants pay security deposits before moving in
4. **Monthly Payments**: Tenants pay rent monthly, with automatic late fees after grace period
5. **Dispute Resolution**: Any party can report disputes, which are resolved by DAO voting
6. **Receipt Generation**: All payments generate cryptographic receipts for record-keeping

## 🔒 Security Features

- ✅ Authorization checks for all sensitive operations
- ✅ Overflow protection in calculations  
- ✅ Deposit and payment validation
- ✅ Dispute voting prevents double-voting
- ✅ DAO membership requires stake

## 📈 Late Fee Structure

- **Base late fee**: 5% of monthly rent
- **Daily penalty**: 100 microSTX per day late
- **Grace period**: Based on block height (≈144 blocks per day)

## 🤝 Contributing

1. Fork the repository
2. Create feature branch
3. Add tests for new functionality
4. Run test suite
5. Submit pull request

## 📄 License

MIT License - see LICENSE file for details
