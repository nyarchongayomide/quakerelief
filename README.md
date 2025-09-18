# Earthquake Relief Oracle 🌍

A decentralized earthquake relief system that automatically triggers aid distribution based on verified seismic data.

## Overview

The Earthquake Relief Oracle is a smart contract system built on Stacks blockchain that:

- **Monitors seismic activity** through trusted oracle data sources
- **Automatically releases emergency funds** when earthquake thresholds are met
- **Manages donor contributions** and fund allocation
- **Provides transparent relief distribution** to affected regions
- **Maintains audit trails** for all transactions and relief efforts

## Core Features

### 🚨 Seismic Data Processing
- Real-time earthquake magnitude monitoring
- Geographic region-based relief targeting
- Configurable threshold settings for aid release
- Multi-source data validation

### 💰 Automated Fund Management
- Donor contribution tracking
- Emergency fund pooling
- Automatic relief distribution
- Balance and allocation management

### 🎯 Relief Distribution
- Geographic targeting based on earthquake epicenter
- Magnitude-based aid calculation
- Multi-stakeholder approval system
- Transparent fund utilization

### 🛡️ Security & Governance
- Oracle data validation mechanisms
- Admin controls and emergency stops
- Audit trail maintenance
- Stakeholder governance features

## Technical Architecture

The system consists of two main smart contracts:

1. **Earthquake Oracle Contract** (`earthquake-oracle.clar`)
   - Manages seismic data ingestion and validation
   - Handles oracle permissions and data integrity
   - Triggers relief events based on earthquake criteria

2. **Relief Distribution Contract** (`relief-distribution.clar`)
   - Manages donor funds and contributions
   - Executes automated relief payments
   - Maintains distribution records and audit trails

## Smart Contract Functions

### Oracle Operations
- Submit earthquake data from authorized sources
- Validate seismic readings and geographic coordinates
- Trigger relief distribution based on magnitude thresholds

### Fund Management
- Accept donations from multiple contributors
- Track fund balances and allocation history
- Execute relief payments to designated recipients

### Administrative Controls
- Manage authorized oracle operators
- Configure earthquake thresholds and relief parameters
- Emergency pause and recovery mechanisms

## Use Cases

1. **Natural Disaster Response**: Immediate financial assistance to earthquake-affected regions
2. **Humanitarian Aid**: Transparent and efficient distribution of relief funds
3. **Insurance Integration**: Automated payouts based on verified seismic events
4. **Government Support**: Rapid deployment of emergency resources

## Technology Stack

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contracts**: Clarity programming language
- **Development**: Clarinet framework
- **Testing**: Clarinet testing suite

## Getting Started

```bash
# Clone the repository
git clone <repository-url>
cd quakerelief

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contributing

This project aims to provide critical infrastructure for disaster relief. Contributions focused on security, efficiency, and reliability are welcome.

## License

Open source - designed for humanitarian impact and disaster relief applications.

---

*Built with Clarity on Stacks - Bringing Bitcoin's security to humanitarian aid distribution.*
