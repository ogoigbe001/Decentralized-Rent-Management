# Decentralized Rent Management - Agent Guide

## Build/Test Commands
- `npm run test` - Run all tests once
- `npm run test:report` - Run tests with coverage and cost reports  
- `npm run test:watch` - Watch mode for continuous testing
- `clarinet check` - Check contract syntax and validity
- `clarinet console` - Interactive REPL for contract testing

## Architecture
- **Stacks blockchain smart contract** written in Clarity language
- **Single contract**: `contracts/Decentralized-Rent-Management.clar` 
- **Test framework**: Vitest with Clarinet SDK and simnet for blockchain simulation
- **Config**: Clarinet.toml defines project and contract settings
- **Test environment**: vitest-environment-clarinet provides blockchain simulation

## Code Style Guidelines
- **Language**: Clarity for smart contracts, TypeScript for tests
- **Naming**: kebab-case for contract functions and variables  
- **Testing**: Use simnet accounts, test both read-only and state-changing functions
- **Imports**: Use `@hirosystems/clarinet-sdk` for testing utilities
- **Contract structure**: Define data maps, variables, and public/read-only functions
- **Error handling**: Use Clarity's built-in error types (err codes)
- **Types**: Leverage Clarity's strong typing system
