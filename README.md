# Medical Research Data Sharing Platform

A decentralized smart contract system for secure, standardized medical research data sharing with privacy protection and collaboration management.

## Overview

This platform enables researchers, institutions, and organizations to:
- Register and standardize medical research data
- Manage privacy protection and consent
- Coordinate collaboration agreements and IP sharing
- Ensure quality assurance and validation
- Track publication and dissemination

## Architecture

The system consists of two main smart contracts:

### 1. Research Data Registry (`research-data-registry.clar`)
- **Data Registration**: Submit and register research datasets
- **Standardization**: Enforce data format standards and interoperability
- **Quality Assurance**: Multi-stage validation workflow (submit → review → certify)
- **Privacy Protection**: Consent hash references and privacy controls

### 2. Collaboration Manager (`collaboration-manager.clar`)
- **Participant Registry**: Manage researcher and institution profiles
- **Consent Management**: Track and validate participant consent
- **IP Sharing Agreements**: Create and manage intellectual property agreements
- **Publication Coordination**: Track publications and dissemination

## Key Features

✅ **Privacy-First**: All sensitive data referenced via cryptographic hashes  
✅ **Standardized**: Enforced data format standards for interoperability  
✅ **Auditable**: Complete audit trail of all operations  
✅ **Collaborative**: Multi-party agreement and coordination  
✅ **Quality Assured**: Built-in validation and review processes  

## Quick Start

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet) (≥1.5.0)
- [Node.js](https://nodejs.org/) (≥18.0.0)

### Installation
```bash
git clone https://github.com/falolaabike204/medical-research-data-sharing.git
cd medical-research-data-sharing
npm install
```

### Testing
```bash
# Check contract syntax
clarinet check

# Run tests
npm test
```

## Contract Functions

### Research Data Registry
- `register-dataset`: Register new research dataset
- `update-dataset`: Update existing dataset metadata
- `submit-for-review`: Submit dataset for quality review
- `approve-dataset`: Approve dataset after review
- `get-dataset`: Retrieve dataset information

### Collaboration Manager
- `register-participant`: Register new researcher/institution
- `create-agreement`: Create IP sharing agreement
- `update-consent`: Update participant consent status
- `create-publication`: Register new publication
- `get-agreement`: Retrieve agreement details

## Data Standards

The platform enforces standardized data formats for:
- Clinical trial data (CDISC SDTM/ADaM)
- Genomic data (FHIR Genomics)
- Imaging data (DICOM)
- Laboratory data (HL7 FHIR)

## Privacy & Security

- **Zero-Knowledge**: Sensitive data never stored on-chain
- **Consent Management**: Granular consent tracking
- **Access Controls**: Role-based permissions
- **Audit Trails**: Complete operation history

## License

MIT License - see LICENSE file for details.

## Contributing

1. Fork the repository
2. Create feature branch (`git checkout -b feature/amazing-feature`)
3. Commit changes (`git commit -m 'Add amazing feature'`)
4. Push to branch (`git push origin feature/amazing-feature`)
5. Open Pull Request

## Contact

For questions or support, please open an issue on GitHub.
