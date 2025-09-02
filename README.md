# 🏠 Housing Grant Distribution Smart Contract

A decentralized housing grant distribution system built on the Stacks blockchain using Clarity smart contracts. This system enables transparent and efficient management of housing assistance programs.

## 🚀 Features

- **Grant Program Management**: Create and manage multiple housing grant programs
- **Application System**: Streamlined application process for potential beneficiaries  
- **Administrative Controls**: Secure admin functions for program oversight
- **Transparent Distribution**: Automated grant distribution with full transparency
- **Real-time Tracking**: Monitor program statistics and application status
- **Fund Management**: Secure contract funding and emergency controls

## 📋 Contract Functions

### Administrative Functions

#### `set-admin`
Transfer admin privileges to a new principal
```clarity
(contract-call? .housing-grant-distribution set-admin 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

#### `create-grant-program`
Create a new housing grant program
```clarity
(contract-call? .housing-grant-distribution create-grant-program 
  "First-Time Buyer Program" 
  "Assistance for first-time home buyers" 
  u100000000000 
  u10000000000)
```

#### `set-application-deadline`
Set the deadline for applications
```clarity
(contract-call? .housing-grant-distribution set-application-deadline u50000)
```

### Public Functions

#### `submit-application`
Submit an application for housing grant
```clarity
(contract-call? .housing-grant-distribution submit-application 
  u1 
  u5000000000 
  "Single mother, need down payment assistance")
```

#### `review-application`
Review and approve/reject applications (admin only)
```clarity
(contract-call? .housing-grant-distribution review-application 
  u1 
  "approved" 
  u5000000000)
```

#### `withdraw-grant`
Withdraw approved grant funds
```clarity
(contract-call? .housing-grant-distribution withdraw-grant u1)
```

### Read-Only Functions

#### `get-program-info`
Get information about a specific grant program
```clarity
(contract-call? .housing-grant-distribution get-program-info u1)
```

#### `get-application-info`
Get details of a specific application
```clarity
(contract-call? .housing-grant-distribution get-application-info u1)
```

#### `get-contract-stats`
Get overall contract statistics
```clarity
(contract-call? .housing-grant-distribution get-contract-stats)
```

## 🛠️ Setup Instructions

### Prerequisites
- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- [Node.js](https://nodejs.org/) for testing

### Installation

1. Clone the repository:
```bash
git clone https://github.com/basketballers899/Housing-Grant-Distribution.git
cd Housing-Grant-Distribution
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
npm test
```

## 🔄 Workflow

1. **Program Creation**: Admin creates housing grant programs with specific budgets and criteria
2. **Application Submission**: Eligible applicants submit applications with required documentation
3. **Review Process**: Admin reviews applications and makes approval/rejection decisions
4. **Fund Distribution**: Approved applicants can withdraw their allocated grant funds
5. **Monitoring**: Track program performance and fund utilization

## 💰 Grant Limits

- **Minimum Grant**: 10 STX (10,000,000 µSTX)
- **Maximum Grant**: 500 STX (500,000,000,000 µSTX)
- **Configurable**: Admin can adjust limits per program

## 🔐 Security Features

- **Admin Controls**: Only designated admin can manage programs and review applications
- **One Application Rule**: Applicants can only apply once per program
- **Budget Protection**: Automatic validation to prevent over-allocation
- **Emergency Controls**: Admin emergency withdrawal capabilities

## 📊 Data Structure

### Grant Programs
- Program ID, name, description
- Budget allocation and utilization
- Maximum grant per applicant
- Active status and creation timestamp

### Applications
- Applicant information and requested amount
- Application status and review details
- Submission and review timestamps
- Associated program linkage

## 🎯 Use Cases

- **First-Time Homebuyer Programs**
- **Down Payment Assistance**
- **Housing Rehabilitation Grants**
- **Emergency Housing Aid**
- **Low-Income Housing Support**

## 🤝 Contributing

1. Fork the repository
2. Create your feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## 📜 License

This project is licensed under the MIT License - see the LICENSE file for details.

## 🐛 Known Issues

- Contract generates warnings about unchecked data (expected for administrative functions)
- Emergency withdrawal function requires careful use in production

## 🔮 Future Enhancements

- Multi-signature admin controls
- Automated eligibility verification
- Integration with external credit scoring
- Mobile application interface
- Advanced reporting and analytics

---

Built with ❤️ using Stacks and Clarity
