# Budget Intention vs Transaction Diff Analyzer

A smart contract system that explains the gap between budget intentions and actual spending behavior, helping users understand why their "no-spend month" includes five small treats per day.

## Overview

This project implements two interconnected smart contracts on the Stacks blockchain using Clarity:

1. **categorization-optimism-filter**: Maps spending categories with optimistic interpretations, allowing users to categorize expenses in ways that align with their psychological comfort (e.g., mapping 'treat' to 'health & wellness' for morale accounting).

2. **subscription-amnesia-resolver**: Identifies and tracks forgotten subscriptions and trial memberships, helping users discover the 19 trials they forgot to cancel since 2019.

## Problem Statement

Many people struggle with the disconnect between their budget intentions and actual spending patterns. Common issues include:

- **Optimistic Categorization**: Rationalizing purchases into budget-friendly categories ("This coffee is self-care!")
- **Subscription Blindness**: Forgetting about recurring charges from old trials and subscriptions
- **Intention-Reality Gap**: Planning a "no-spend month" while making small daily purchases

This system provides transparency and awareness through blockchain-based tracking and analysis.

## Features

### Categorization Optimism Filter

- Register spending categories with custom mappings
- Track optimistic reclassifications of expenses
- Analyze patterns in category justifications
- Generate reports on spending rationalization behavior

### Subscription Amnesia Resolver

- Register and track subscription services
- Identify forgotten trials and auto-renewals
- Calculate total cost of forgotten subscriptions
- Alert users to long-running unused services

## Smart Contract Architecture

Both contracts are designed as standalone modules with no cross-contract dependencies or trait usage, following clean Clarity best practices.

### Data Structures

- **Category mappings**: Link original spend categories to rationalized ones
- **Subscription records**: Track service names, costs, and sign-up dates
- **User profiles**: Maintain spending and subscription history per user
- **Analytics data**: Aggregate statistics for insights

### Core Functions

- **Public functions**: User-facing operations for registration, updates, and queries
- **Read-only functions**: Safe data retrieval without state changes
- **Private functions**: Internal utilities for validation and calculations

## Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet's built-in testing suite

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>

# Navigate to project directory
cd Budget-Intention-vs-Transaction-Diff-Analyzer

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local development console
clarinet console
```

## Contract Usage

### Categorization Optimism Filter

```clarity
;; Register a new category mapping
(contract-call? .categorization-optimism-filter register-category-mapping 
  "treat" "health-and-wellness" "morale accounting")

;; Query category mapping
(contract-call? .categorization-optimism-filter get-category-mapping "treat")
```

### Subscription Amnesia Resolver

```clarity
;; Register a forgotten subscription
(contract-call? .subscription-amnesia-resolver register-subscription 
  "streaming-service" u999 u2019)

;; Get total forgotten subscription costs
(contract-call? .subscription-amnesia-resolver calculate-total-forgotten-cost tx-sender)
```

## Project Structure

```
Budget-Intention-vs-Transaction-Diff-Analyzer/
├── contracts/
│   ├── categorization-optimism-filter.clar
│   └── subscription-amnesia-resolver.clar
├── tests/
│   ├── categorization-optimism-filter_test.ts
│   └── subscription-amnesia-resolver_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Security Considerations

- All user data is associated with the transaction sender's principal
- No admin privileges or centralized control
- Immutable historical records for audit trails
- Input validation on all public functions

## Testing

The project includes comprehensive test suites for both contracts:

```bash
npm test
```

Tests cover:
- Category mapping registration and retrieval
- Subscription tracking and calculation
- Edge cases and error handling
- Data integrity and validation

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## Use Cases

- **Personal Finance**: Individuals tracking spending habits
- **Financial Advisors**: Tools for client spending analysis
- **Budget Apps**: Integration with existing financial platforms
- **Research**: Behavioral economics studies on spending rationalization

## Roadmap

- [ ] Enhanced analytics and reporting features
- [ ] Integration with external financial data sources
- [ ] Mobile wallet support
- [ ] Multi-currency support
- [ ] AI-powered spending pattern detection

## License

MIT License - see LICENSE file for details

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Contact the development team
- Review the documentation

## Acknowledgments

Built with Clarity on the Stacks blockchain, leveraging Bitcoin's security for transparent financial tracking.
