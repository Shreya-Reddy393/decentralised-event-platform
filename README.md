# Decentralised Event Platform

A blockchain-based platform for organising and coordinating community events without centralised control. This system empowers communities to plan events democratically, share resources efficiently, and manage ticketing fairly.

## Overview

The Decentralised Event Platform consists of two core smart contracts built with Clarity on the Stacks blockchain:

### Event Coordination Contract
- **Democratic Event Planning**: Community members can propose events and vote on them collectively
- **Resource Sharing**: Equipment lending system for event organisers
- **Venue Management**: Decentralised venue booking through community networks
- **Marketing Tools**: Community-driven promotion and engagement features

### Community Calendar Contract
- **Integrated Calendar**: Conflict resolution and scheduling optimisation
- **Fair Ticketing**: Transparent attendance tracking with equitable access policies
- **Feedback System**: Continuous improvement through community input
- **Recognition System**: Rewards for successful event organisers

## Features

- **Democratic Governance**: All event decisions made through community voting
- **Resource Efficiency**: Shared equipment and venue coordination
- **Transparent Ticketing**: Fair distribution without scalping or favouritism
- **Community Recognition**: Incentive system for active contributors
- **Conflict Resolution**: Automated scheduling to prevent overlaps
- **Feedback Integration**: Continuous platform improvement

## Smart Contract Architecture

### Event Coordination Contract
Handles the core event planning functionality with community input and democratic decision-making processes.

### Community Calendar Contract
Manages the scheduling, ticketing, and feedback systems with integrated calendar functionality.

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- [Node.js](https://nodejs.org/) for testing
- Stacks wallet for blockchain interaction

### Installation

1. Clone the repository:
```bash
git clone https://github.com/Shreya-Reddy393/decentralised-event-platform.git
cd decentralised-event-platform
```

2. Install dependencies:
```bash
npm install
```

3. Run contract checks:
```bash
clarinet check
```

4. Run tests:
```bash
npm test
```

## Usage

### Event Creation
Community members can propose new events by calling the event coordination contract with event details, required resources, and proposed dates.

### Voting
Other community members vote on proposed events, with the contract automatically tallying votes and determining event approval.

### Resource Booking
Approved events can request resources through the sharing system, with availability managed automatically.

### Ticketing
The community calendar contract handles ticket distribution based on fair access policies and community standing.

## Development

### Contract Structure
```
contracts/
├── event-coordination.clar    # Event planning and resource sharing
└── community-calendar.clar    # Calendar, ticketing, and feedback
```

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run `clarinet check` to validate syntax
6. Submit a pull request

## License

This project is open source and available under the [MIT License](LICENSE).

## Community

Join our community to participate in platform governance and event planning:

- **Governance**: Participate in platform decisions
- **Event Planning**: Propose and organise community events
- **Resource Sharing**: Contribute equipment and venues
- **Feedback**: Help improve the platform

## Roadmap

- [ ] Mobile app integration
- [ ] Cross-chain compatibility
- [ ] Advanced analytics dashboard
- [ ] Integration with external calendar systems
- [ ] Multi-language support

## Support

For questions, bug reports, or feature requests, please open an issue on GitHub or reach out to the community channels.