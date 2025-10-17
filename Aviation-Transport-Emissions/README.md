# Aviation Emissions and Carbon Credits Trading Platform

## Overview

This smart contract provides a comprehensive blockchain-based system for tracking aviation carbon emissions, managing carbon credit trading between airlines, ensuring regulatory compliance, and monitoring sustainability goals within the aviation industry.

## Features

### Core Functionality

- **Airline Registry Management**: Register and manage airline companies with IATA codes and administrative controls
- **Flight Emissions Tracking**: Record and verify detailed emissions data for individual flights
- **Carbon Credit Marketplace**: Buy and sell carbon credits between airlines
- **Regulatory Compliance**: Monitor and enforce emission standards with penalty systems
- **Sustainability Goals**: Set and track emission reduction targets
- **Offset Projects**: Submit and verify carbon offset initiatives

## Contract Architecture

### Data Structures

#### Airline Registry
Stores comprehensive airline information including:
- Legal name and IATA code
- Administrator address
- Flight count and total emissions
- Environmental rating
- Active status

#### Flight Database
Records detailed flight information:
- Operating airline and flight designation
- Origin and destination codes
- Distance, fuel consumption, and passenger count
- Calculated CO2 emissions
- Verification status

#### Credit Marketplace
Manages carbon credit listings with:
- Seller information and company affiliation
- Available credits and pricing
- Expiration blocks
- Verification proof hashes

#### Compliance System
Tracks regulatory compliance through:
- Defined compliance periods with emission limits
- Company compliance records
- Penalty calculations
- Credit offsetting mechanisms

## Key Functions

### Airline Management

**register-airline**
```clarity
(register-airline (name (string-ascii 50)) (code (string-ascii 3)))
```
Registers a new airline company in the system with a unique IATA code.

**grant-staff-access**
```clarity
(grant-staff-access (company uint) (staff-member principal))
```
Grants operational permissions to staff members for company actions.

**deactivate-airline**
```clarity
(deactivate-airline (company uint))
```
Deactivates an airline company in the registry.

### Flight Operations

**record-flight**
```clarity
(record-flight (airline uint) (flight-number (string-ascii 10)) 
               (origin (string-ascii 4)) (destination (string-ascii 4))
               (distance uint) (fuel uint) (passengers uint))
```
Records emissions data for a completed flight. Automatically calculates CO2 emissions based on fuel consumption using the conversion factor of 2.64 kg CO2 per liter of aviation fuel.

**verify-flight**
```clarity
(verify-flight (flight uint))
```
Admin-only function to verify the accuracy of flight records.

### Sustainability Management

**set-sustainability-goals**
```clarity
(set-sustainability-goals (company uint) (reduction-percent uint) 
                          (target uint) (baseline uint) (baseline-emissions uint))
```
Establishes emission reduction targets for an airline.

**submit-offset-project**
```clarity
(submit-offset-project (company uint) (year uint) 
                       (offset-amount uint) (proof (buff 32)))
```
Submits carbon offset projects for regulatory approval.

**approve-offset-project**
```clarity
(approve-offset-project (company uint) (year uint))
```
Admin function to approve verified offset projects.

### Carbon Credit Trading

**create-credit-listing**
```clarity
(create-credit-listing (company uint) (credits uint) (price uint)
                       (duration-blocks uint) (proof (buff 32)))
```
Creates a marketplace listing to sell carbon credits.

**purchase-credits**
```clarity
(purchase-credits (listing uint) (amount uint) (buyer-company uint))
```
Purchases carbon credits from an active marketplace listing.

### Regulatory Compliance

**create-compliance-period**
```clarity
(create-compliance-period (duration uint) (max-emissions uint) (penalty uint))
```
Admin function to establish regulatory compliance periods with emission limits.

**assess-compliance**
```clarity
(assess-compliance (company uint) (period uint))
```
Evaluates airline compliance against regulatory standards for a specific period.

**pay-compliance-penalty**
```clarity
(pay-compliance-penalty (company uint) (period uint))
```
Pays penalties for exceeding emission limits during a compliance period.

**apply-credits-to-compliance**
```clarity
(apply-credits-to-compliance (company uint) (period uint) (credits uint))
```
Uses purchased carbon credits to offset excess emissions.

## Read-Only Functions

### Information Retrieval

- `get-airline-info`: Retrieve airline company details
- `get-flight-data`: Access flight emissions records
- `get-listing-info`: View marketplace listing details
- `get-credit-balance`: Check company carbon credit balance
- `get-period-info`: Get compliance period information
- `get-compliance-record`: View compliance assessment results
- `get-sustainability-goals`: Access company sustainability targets
- `get-offset-project`: Retrieve offset project details
- `get-company-metrics`: Get comprehensive performance metrics

### System Status

- `get-flight-counter`: Current flight ID counter
- `get-airline-counter`: Current airline ID counter
- `get-carbon-price`: Current carbon pricing rate
- `estimate-emission-cost`: Calculate cost for emission amount

## Error Codes

- `ERR-NOT-AUTHORIZED (u100)`: Caller lacks required permissions
- `ERR-DATA-NOT-FOUND (u101)`: Requested data does not exist
- `ERR-INVALID-PARAMETERS (u102)`: Invalid input parameters
- `ERR-PERMISSION-DENIED (u103)`: Access permission denied
- `ERR-ALREADY-EXISTS (u104)`: Entity already registered
- `ERR-INSUFFICIENT-BALANCE (u105)`: Insufficient credit balance
- `ERR-OFFER-EXPIRED (u106)`: Marketplace listing expired
- `ERR-INVALID-STATUS (u107)`: Invalid status for operation
- `ERR-STRING-TOO-SHORT (u108)`: String input too short
- `ERR-NUMBER-OUT-OF-RANGE (u109)`: Numeric value out of range

## Emissions Calculations

### CO2 Calculation
The contract uses a standard aviation emissions factor:
- **2.64 kg CO2 per liter of jet fuel**

Formula: `CO2 emissions (kg) = Fuel consumed (liters) × 2.64`

### Environmental Rating
Airlines receive environmental scores (0-100) based on average emissions per flight:
- Scores calculated using: `100 - (average_emissions / 100)`
- Maximum score when average emissions ≤ 5,000 kg per flight
- Minimum score (0) when emissions exceed 50,000 kg per flight

## Access Control

### Permission Levels

1. **Contract Admin**: Full system control including verification and compliance period creation
2. **Airline Admin**: Company-level management and staff permission control
3. **Authorized Staff**: Flight recording and operational functions for assigned company

## Usage Guidelines

### Getting Started

1. Register your airline using `register-airline`
2. Grant access to staff members via `grant-staff-access`
3. Begin recording flights with `record-flight`
4. Monitor compliance through `assess-compliance`
5. Trade credits via marketplace functions

### Best Practices

- Verify all flight records for accurate emissions tracking
- Set realistic sustainability goals aligned with industry standards
- Monitor credit balances to ensure compliance capability
- Submit offset projects with comprehensive verification proof
- Regularly assess compliance status before period deadlines

## Integration Considerations

### Frontend Integration
- Query read-only functions for dashboard displays
- Implement permission checks before showing action buttons
- Monitor block height for listing expirations
- Display environmental ratings and compliance status

### Data Analytics
- Aggregate flight data for trend analysis
- Calculate fleet-wide efficiency metrics
- Track progress toward sustainability goals
- Generate compliance reports

## Security Features

- Principal validation for all user inputs
- Permission-based access control
- String length and format validation
- Numeric range checks
- Duplicate prevention mechanisms
- Transaction authorization requirements