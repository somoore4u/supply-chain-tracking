# Supply Chain Tracking System

A blockchain-based supply chain tracking system built with Clarity smart contracts on the Stacks blockchain.

## Overview

This project provides a comprehensive solution for tracking products through the supply chain using blockchain technology. The system ensures transparency, authenticity, and traceability of products from manufacturer to end consumer.

## Architecture

### Smart Contracts

1. **Product Registry Contract**
   - Registers and authenticates products
   - Manages product metadata and ownership
   - Tracks product lifecycle events

2. **Shipment Tracker Contract**
   - Records product movement across supply chain checkpoints
   - Manages shipment status and location data
   - Provides real-time tracking capabilities

## Features

- **Product Authentication**: Verify product authenticity and prevent counterfeiting
- **Supply Chain Transparency**: Track products from origin to destination
- **Checkpoint Management**: Record key milestones in the supply chain
- **Ownership Tracking**: Monitor product ownership changes
- **Real-time Updates**: Get live updates on shipment status and location

## Technology Stack

- **Blockchain**: Stacks Network
- **Smart Contracts**: Clarity Language
- **Development Framework**: Clarinet
- **Testing**: Clarinet Testing Framework

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet)
- [Node.js](https://nodejs.org/)
- [Git](https://git-scm.com/)

### Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/somoore4u/supply-chain-tracking.git
   cd supply-chain-tracking
   ```

2. Install dependencies:
   ```bash
   npm install
   ```

3. Check contract syntax:
   ```bash
   clarinet check
   ```

4. Run tests:
   ```bash
   clarinet test
   ```

## Usage

### Product Registration

Products can be registered in the system by authorized manufacturers or suppliers. Each product receives a unique identifier and metadata stored on the blockchain.

### Shipment Tracking

As products move through the supply chain, each checkpoint is recorded with timestamp, location, and status information.

### Verification

Consumers and stakeholders can verify product authenticity and trace its complete journey through the supply chain.

## Contract Functions

### Product Registry

- `register-product`: Register a new product in the system
- `get-product-info`: Retrieve product information
- `transfer-ownership`: Transfer product ownership
- `update-product-status`: Update product lifecycle status

### Shipment Tracker

- `create-shipment`: Initialize a new shipment
- `update-checkpoint`: Record a new checkpoint
- `get-shipment-status`: Retrieve current shipment status
- `get-tracking-history`: Get complete tracking history

## Testing

Run the test suite:

```bash
clarinet test
```

## Deployment

1. Configure network settings in `settings/` directory
2. Deploy to devnet:
   ```bash
   clarinet integrate
   ```
3. Deploy to testnet or mainnet using deployment scripts

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Security Considerations

- All smart contracts have been designed with security best practices
- Input validation is implemented for all public functions
- Access controls are enforced where appropriate
- Regular security audits are recommended for production deployment

## Support

For support and questions, please open an issue on GitHub or contact the development team.
