# SAP IS-U Billing Exception Audit

An executable ABAP portfolio project by Rajesh Khatei. It demonstrates how a
utilities billing analyst can review meter readings, recalculate a simplified
electricity bill and prioritize exceptions in an ALV grid.

The report runs on synthetic meter readings and demo tariffs. The calculation
uses one cumulative register per installation and applies three consumption
slabs plus a fixed charge. Production IS-U rating and invoicing are outside
this demo, including taxes, proration, meter exchanges and rollover handling.

## Run in SAP GUI

1. Open SE38 in a classic ABAP development or sandbox system with ABAP 7.50 or later.
2. Create executable program `ZISU_BILLING_AUDIT` and enable **Fixed point arithmetic** in its attributes.
3. Paste `zisu_billing_audit.abap`, check the syntax, activate and execute with F8.
4. Leave the installation blank for the full dataset. Default thresholds are
   50% above baseline and ₹1.00 of absolute difference from the expected bill.

| Parameter | Meaning |
|---|---|
| P_INST | Optional installation filter, for example `INST000002` |
| P_PCT | Maximum increase above a positive historical baseline |
| P_DIFF | Maximum absolute amount variance in INR |
| P_FLAG | Show warnings and errors only |

A variance equal to its threshold is accepted. The output shows one finding per
row. Errors take precedence over warnings. Amount variance takes precedence
over estimated readings, zero consumption and high consumption. The header
counts the rows currently shown.

## Expected output with default parameters

| Installation | Finding | Expected INR |
|---|---|---:|
| INST000001 | WITHIN_LIMITS | 575.00 |
| INST000002 | AMOUNT_VARIANCE | 575.00 |
| INST000003 | HIGH_CONSUMPTION | 1,025.00 |
| INST000004 | ESTIMATED_READING | 290.00 |
| INST000005 | REGISTER_DECREASE | |
| INST000006 | UNKNOWN_TARIFF | |
| INST000007 | WITHIN_LIMITS | 2,550.00 |
| INST000008 | ZERO_CONSUMPTION | 50.00 |
| INST000009 | INVALID_MULTIPLIER | |
| INST000010 (two rows) | DUPLICATE_PERIOD | |

The full run should show **2 PASS, 4 WARN and 5 ERROR**. Error rows that
cannot be priced leave the calculated numeric fields at their initial values.

### Worked example

For `INST000007`, the register advances from 500 to 700 and the multiplier is
2, giving 400 kWh. The commercial tariff charges 150 kWh × ₹5.00, 200 kWh ×
₹6.50 and 50 kWh × ₹8.00. Adding the ₹100.00 fixed charge gives ₹2,550.00.

## Publish on GitHub

Suggested repository name: `sap-isu-billing-audit`.

Create an empty GitHub repository and upload this README and the ABAP source
using **Add file → Upload files**, or run the following from the extracted
project folder after replacing the remote URL.

```bash
git init -b main
git add README.md zisu_billing_audit.abap
git commit -m "Add SAP IS-U billing exception audit report"
git remote add origin https://github.com/YOUR_USERNAME/sap-isu-billing-audit.git
git push -u origin main
```
