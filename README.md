# 🎓 Transparent Public Scholarship Fund

A decentralized scholarship platform built on the Stacks blockchain that ensures transparent and accountable distribution of educational funding.

## 🌟 Overview

The Transparent Public Scholarship Fund is a smart contract that enables the creation and management of scholarship programs with complete transparency. Donors can contribute funds, scholarship creators can establish programs, students can apply, and reviewers can evaluate applications—all recorded immutably on the blockchain.

## ✨ Key Features

- 💰 **Transparent Funding**: All donations and fund distributions are publicly verifiable
- 🏆 **Scholarship Creation**: Anyone can create scholarship programs with customizable criteria
- 📝 **Application System**: Students can submit applications with essays, GPA, and financial need information
- 👥 **Review Process**: Authorized reviewers can approve or reject applications
- 🔒 **Secure Transfers**: Automatic fund distribution to approved scholarship recipients
- 📊 **Full Audit Trail**: Complete history of all transactions and decisions

## 🚀 Quick Start

### Prerequisites

- [Clarinet](https://docs.hiro.so/stacks/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository:
```bash
git clone https://github.com/your-username/Transparent-Public-Scholarship-Fund.git
cd Transparent-Public-Scholarship-Fund
```

2. Check contract validity:
```bash
clarinet check
```

3. Run tests:
```bash
npm install
npm test
```

## 📖 Usage Guide

### 🔧 For Contract Administrators

**Initialize the contract:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund initialize)
```

**Add reviewers:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund add-reviewer 'SP2ABC123...)
```

### 💝 For Donors

**Donate to the fund:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund donate-to-fund u1000000)
```

### 🏫 For Scholarship Creators

**Create a new scholarship:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund create-scholarship
    "Computer Science Excellence Award"
    "Scholarship for outstanding CS students with financial need"
    u500000
    u1000
    u5)
```

### 🎓 For Students

**Apply for a scholarship:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund apply-for-scholarship
    u1
    "My essay about why I deserve this scholarship..."
    u350
    u8)
```

### 👨‍⚖️ For Reviewers

**Review an application:**
```clarity
(contract-call? .Transparent-Public-Scholarship-Fund review-application u1 true)
```

## 📊 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `initialize` | Initialize contract and set owner as reviewer | None |
| `add-reviewer` | Add authorized reviewer | `reviewer: principal` |
| `remove-reviewer` | Remove reviewer (owner only) | `reviewer: principal` |
| `donate-to-fund` | Contribute STX to scholarship fund | `amount: uint` |
| `create-scholarship` | Create new scholarship program | `title, description, amount, deadline, max-recipients` |
| `apply-for-scholarship` | Submit scholarship application | `scholarship-id, essay, gpa, financial-need` |
| `review-application` | Approve or reject application | `application-id, approve: bool` |
| `close-scholarship` | Deactivate scholarship program | `scholarship-id` |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|----------|
| `get-scholarship` | Get scholarship details | `scholarship data` |
| `get-application` | Get application details | `application data` |
| `get-fund-balance` | Get current fund balance | `uint` |
| `get-user-applications` | Get user's applications | `list of application IDs` |
| `is-reviewer` | Check if user is reviewer | `bool` |

## 🔍 Data Structures

### Scholarship
- `title`: Scholarship name (max 100 chars)
- `description`: Detailed description (max 500 chars)
- `amount`: Award amount in microSTX
- `deadline`: Application deadline (block height)
- `max-recipients`: Maximum number of recipients
- `current-recipients`: Current number of awarded recipients
- `creator`: Principal who created the scholarship
- `active`: Whether scholarship is accepting applications

### Application
- `scholarship-id`: Target scholarship ID
- `applicant`: Student's principal
- `essay`: Application essay (max 1000 chars)
- `gpa`: GPA (0-400 scale)
- `financial-need`: Financial need rating (1-10)
- `status`: "pending", "approved", or "rejected"
- `applied-at`: Application submission block
- `reviewed-at`: Review completion block (optional)

## 🎯 GPA and Financial Need Scales

- **GPA Scale**: 0-400 (equivalent to 0.00-4.00 GPA)
- **Financial Need**: 1-10 scale (1 = minimal need, 10 = maximum need)

## 🔒 Security Features

- **Access Control**: Only authorized reviewers can approve applications
- **Anti-Double Application**: Users cannot apply twice for the same scholarship
- **Deadline Enforcement**: Applications rejected after deadline
- **Fund Validation**: Scholarships can only be created if sufficient funds exist
- **Recipient Limits**: Enforces maximum recipients per scholarship

## 🧪 Testing

Run the complete test suite:
```bash
npm test
```

Tests cover:
- Contract initialization
- Fund donations
- Scholarship creation and management
- Application submission and review
- Access control and security measures

## 📝 Error Codes

- `u100`: Owner-only operation
- `u101`: Resource not found
- `u102`: Unauthorized access
- `u103`: Invalid amount
- `u104`: Insufficient funds
- `u105`: Resource already exists
- `u106`: Invalid status
- `u107`: Application period closed



## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## 🚀 Deployment

To deploy on Stacks mainnet or testnet, use Clarinet's deployment features:

```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

## 💡 Future Enhancements

- Multi-signature approval process
- Automatic recurring scholarships
- Integration with academic institutions
- Mobile application interface
- Advanced analytics dashboard

---

Made with ❤️ for education transparency and accessibility
