# Automated Joiner Onboarding in Microsoft Entra ID

**IAM-101 Lab** | PowerShell, Microsoft Graph, dynamic groups, and Temporary Access Pass

This lab automates the joiner stage of the identity lifecycle. A PowerShell script reads an HR feed, provisions 20 accounts in Microsoft Entra ID through Microsoft Graph, assigns managers, and logs the result of every row. Dynamic groups assign access by department, and new hires complete their first sign-in with a Temporary Access Pass instead of a password.

## About This Series

IAM-101 is the first of 11 labs covering identity and access management in Microsoft Entra ID, from provisioning and access control through governance, automation, and incident response. Each lab documents the design, implementation, validation, and production considerations.

| | |
| --- | --- |
| **Author** | Markil Johnson |
| **Environment** | Dedicated Microsoft Entra ID P2 lab tenant |
| **Focus areas** | Identity lifecycle, access governance, privileged access, authentication, and automation |

### Lab Roadmap

| Phase | Lab | Topic | Status |
| --- | --- | --- | --- |
| 1. Foundation | IAM-101 | Automated Joiner Onboarding | Complete |
| 1. Foundation | IAM-103 | [Conditional Access and Emergency Access Accounts](https://github.com/Only1MJ/Conditional-Access-Rollout-in-Microsoft-Entra-ID) | Complete |
| 1. Foundation | IAM-104 | SAML Single Sign-On | Planned |
| 2. Access Control | IAM-105 | Privileged Identity Management (PIM) | Planned |
| 2. Access Control | IAM-107 | Access Packages | Planned |
| 2. Access Control | IAM-106 | Access Reviews | Planned |
| 3. Lifecycle and Automation | IAM-102 | Offboarding | Planned |
| 3. Lifecycle and Automation | IAM-108 | SCIM Provisioning | Planned |
| 3. Lifecycle and Automation | IAM-110 | Microsoft Graph Automation | Planned |
| 4. External Access and Incidents | IAM-111 | Guest Access | Planned |
| 4. External Access and Incidents | IAM-112 | Identity Incident Response | Planned |

## Walkthrough Video

https://github.com/user-attachments/assets/d0e54f04-51ca-4512-9aad-e52ea3f37b32

## Results

| Outcome | Detail |
| --- | --- |
| 20 accounts provisioned | Sourced from an HR feed (CSV) |
| 4 dynamic groups | Finance, HR, IT, and Marketing |
| 5 members per group | Placed by rule, none added by hand |
| Passwordless first sign-in | Tested as a new hire with a Temporary Access Pass |

## Why This Matters

Manual onboarding tends to go wrong in three ways:

- **Late access:** new hires wait for accounts and permissions.
- **Inconsistent access:** two people in the same role end up in different groups.
- **Weak audit evidence:** nobody can show who was given access, when, or why.

This lab addresses all three. Accounts come from one HR feed, group membership follows the department attribute, and every row is logged. The group rules also check that the account is enabled, so disabling a user removes them from their department group.

## Files

| File | Purpose |
| --- | --- |
| [joiner.ps1](joiner.ps1) | Creates users, sets managers, and logs every row |
| [joiners.csv](joiners.csv) | HR feed with 20 test identities |

## Prerequisites

- PowerShell 7
- A Microsoft Entra ID test tenant with P1 licensing or higher for dynamic groups (this lab was built on P2)
- An admin account that can create users and groups and consent to Microsoft Graph permissions

## How It Works

```mermaid
flowchart LR
    A[HR feed CSV] --> B[joiner.ps1]
    B --> C[Microsoft Graph]
    C --> D[Entra ID user and manager]
    D --> E[Dynamic department group]
    D --> F[Sign-in with Temporary Access Pass]
    B --> G[CSV log]
```

### 1. Dynamic groups

I created four security groups with Dynamic User membership: `SG-Dept-Finance`, `SG-Dept-HR`, `SG-Dept-IT`, and `SG-Dept-Marketing`. Each rule checks the department and that the account is enabled:

```text
(user.department -eq "Finance") and (user.accountEnabled -eq true)
```

![Dynamic membership rule for the Finance group: department equals Finance and the account is enabled](images/01-dynamic-group-rule%20%281%29.png)

### 2. HR feed

PowerShell generates `joiners.csv` with 20 test identities across four departments. Each row has an employee ID, name, department, and job title. The first hire in each department is the manager for the rest.

### 3. Joiner script

For each row, `joiner.ps1`:

- Checks that the required fields are present
- Skips the row if the employee ID already exists, which prevents duplicate accounts on a re-run
- Creates the user with a random password that must be changed at next sign-in
- Sets the manager, if one is listed
- Records the row as `Created`, `Skipped`, `WhatIf`, or `Failed` in a timestamped CSV log

The `-WhatIf` switch does a dry run without creating anything:

```powershell
Install-Module Microsoft.Graph.Users, Microsoft.Graph.Groups -Scope CurrentUser
Connect-MgGraph -Scopes "User.ReadWrite.All","Group.ReadWrite.All" -NoWelcome
./joiner.ps1 -Domain "yourtenant.onmicrosoft.com" -WhatIf
```

**Before you run it:** replace `yourtenant` in the command and in the `ManagerUpn` column of `joiners.csv` with your own tenant name, or the manager lookups will fail. When the dry run looks right, run the command again without `-WhatIf` to create the users.

![Dry run result showing 20 rows with the status WhatIf](images/03-dry-run-passed%20%281%29.png)

### 4. Access check

After the accounts were created, I opened each group in the Entra admin center and confirmed that it had five members.

![SG-Dept-IT group in the Entra admin center with five members](images/04-group-members%20%281%29.png)

### 5. First sign-in

I enabled Temporary Access Pass in the authentication methods policy, with a 1-hour default lifetime and an 8-hour maximum. I then signed in as a new hire and confirmed that the job title from the HR feed appeared on the profile.

![New hire Ana Lab signed in, with the job title Accountant from the HR feed](images/05-first-sign-in%20%281%29.png)

## Troubleshooting

![First script run showing 20 rows with the status Failed](images/02-first-run-failed%20%281%29.png)

| Problem | Cause | Fix |
| --- | --- | --- |
| All 20 rows failed: `Get-MgUser` not recognized | Microsoft Graph modules were not installed | Installed the modules, restarted PowerShell, and confirmed the commands |
| `joiner.ps1` not recognized | The script had not been saved as a file | Saved it as `joiner.ps1` |
| All 20 rows failed again | The new PowerShell session was not signed in to Graph | Ran `Connect-MgGraph` again, then passed a dry run on all 20 rows |

The per-row log made the first failure quick to trace.

## What I'd Change in Production

| Lab setup | Production change |
| --- | --- |
| Temporary Access Pass is enabled for all users and can be reused until it expires | Limit it to a new-hire group and make each pass one-time use |
| The script runs under an interactive admin sign-in | Run it as an unattended job with a managed identity or certificate, using only the Graph permissions it needs |
| The HR feed is a CSV file | Connect to the HR system through an API or inbound provisioning |
| Logs are saved on the local machine | Send them to central, tamper-resistant storage with alerts on failures |

**Known limitation:** the script creates the user before setting the manager. If the manager step fails, the row is logged as `Failed` even though the account exists, and a re-run skips that user. A production version would log this as a partial success and set the missing manager on the next run.

## IAM Concepts Demonstrated

- Joiner stage of the joiner-mover-leaver (JML) lifecycle
- Attribute-driven group membership as a foundation for role-based access control (RBAC)
- Dry runs, duplicate checks, and logging for safer provisioning
- Passwordless onboarding with a time-limited credential

## Author

**Markil Johnson**, IAM/PAM Engineer

[LinkedIn](https://www.linkedin.com/in/markiljohnson) | [GitHub](https://github.com/Only1MJ)
