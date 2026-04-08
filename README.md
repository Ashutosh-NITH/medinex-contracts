# 🏥 MediNex Smart Contracts (Move / Aptos)

MediNex is a **decentralized healthcare data management system** built using Move smart contracts. It enables **secure patient data storage, controlled access sharing, doctor verification, and cryptographic report signing**.

---

## 🚀 Overview

This project consists of multiple interconnected smart contracts that together provide:

* 👤 Patient registration & profile management
* 🩺 Doctor registration & verification
* 📄 Secure report storage (IPFS CID-based)
* 🔐 Fine-grained access control for reports
* ✍️ Cryptographic doctor signatures for authenticity

---

## 📦 Smart Contract Modules

### 1. **PatientRegistryContract**

Handles patient onboarding and profile updates.

#### Features:

* Register patient
* Update profile (encrypted hash)
* Manage AI consent
* Fetch patient data

---

### 2. **DoctorRegistryContract**

Maintains a verified registry of doctors using NMR ID.

#### Features:

* Register doctor with medical credentials
* Prevent duplicate NMR IDs
* Update doctor profile
* Fetch doctor details

---

### 3. **PatientReportsContract**

Manages patient medical reports using decentralized storage (CID).

#### Features:

* Upload reports (stored as CID hash)
* Fetch report by ID
* List all report IDs
* Auto-generate unique report IDs

---

### 4. **ReportIDRegister**

Global ID generator for reports.

#### Features:

* Generates unique report IDs
* Maps report → patient address

---

### 5. **ReportAccessContract**

Implements secure access control between patients and doctors.

#### Features:

* Request access to reports
* Grant access (with encrypted AES key)
* Revoke access
* Track request status (Pending / Granted / Revoked)
* Doctor retrieves encrypted key

---

### 6. **ReportSignatureContract**

Handles digital signing of reports by doctors.

#### Features:

* Patient requests signature
* Doctor signs report (Ed25519)
* Multiple signatures per report
* Signature verification support
* Track signature status (Pending / Signed / Declined)

---

## 🔐 Security Model

* 🔑 Reports stored off-chain (e.g., IPFS) → only CID stored on-chain
* 🔒 AES encryption for report content
* 🔁 AES key encrypted with doctor’s public key
* ✍️ Ed25519 signatures ensure authenticity
* 👤 Access strictly controlled by patient

---

## ⚙️ Setup & Deployment

### 1. Prerequisites

* Install **Aptos CLI**

```bash
curl -fsSL https://aptos.dev/scripts/install_cli.py | python3
```

* Initialize Aptos project:

```bash
aptos init
```

---

### 2. Project Structure

```
/sources
 ├── PatientRegistry.move
 ├── DoctorRegistry.move
 ├── PatientReports.move
 ├── ReportIDRegister.move
 ├── ReportAccess.move
 ├── ReportSignature.move
```

---

### 3. Compile Contracts

```bash
aptos move compile
```

---

### 4. Deploy Contracts

```bash
aptos move publish
```

---

### 5. Initialize Core Modules

Run these once after deployment:

#### Initialize Report ID Register

```bash
aptos move run --function-id <addr>::ReportIDRegister::init
```

#### Initialize Doctor Registry

```bash
aptos move run --function-id <addr>::DoctorRegistryContract::initRegistry
```

#### Initialize Signature Store

```bash
aptos move run --function-id <addr>::ReportSignatureContract::initSignatureStore
```

---

## 🔄 Typical Workflow

### 👤 Patient

1. Register
2. Upload report (CID)
3. Request doctor signature
4. Grant access to doctor

### 🩺 Doctor

1. Register with NMR ID
2. Request report access
3. Receive encrypted key
4. Decrypt & verify report
5. Sign report

---

## 📡 Key Design Decisions

* **Decentralization First** → No centralized server
* **Privacy by Design** → Data always encrypted
* **Composable Contracts** → Modular architecture
* **Gas Efficient** → Uses tables & vectors carefully

---

## ⚠️ Error Handling

Each module uses custom error codes for:

* Invalid access
* Duplicate entries
* Unauthorized actions
* Missing resources

---

## 📌 Future Improvements

* 🔍 On-chain signature verification
* 📱 Frontend (Flutter / React integration)
* 🌐 IPFS pinning service
* 🧠 AI-assisted diagnosis (with consent)

---

## 🤝 Contributing

Feel free to fork, improve, and submit PRs 🚀

---

## 📄 License

MIT License

---

## 💡 Summary

MediNex provides a **secure, scalable, and decentralized healthcare data ecosystem** where:

* Patients own their data
* Doctors access only with permission
* Reports are verifiable & tamper-proof

---
