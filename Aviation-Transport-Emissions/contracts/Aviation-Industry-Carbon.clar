;; Aviation Emissions and Carbon Credits Trading Platform Contract
;; This smart contract provides a comprehensive blockchain-based system for tracking aviation 
;; carbon emissions, managing carbon credit trading between airlines, ensuring regulatory 
;; compliance, and monitoring sustainability goals within the aviation industry.

;; Contract owner definition
(define-constant contract-admin tx-sender)

;; Error code constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-DATA-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PARAMETERS (err u102))
(define-constant ERR-PERMISSION-DENIED (err u103))
(define-constant ERR-ALREADY-EXISTS (err u104))
(define-constant ERR-INSUFFICIENT-BALANCE (err u105))
(define-constant ERR-OFFER-EXPIRED (err u106))
(define-constant ERR-INVALID-STATUS (err u107))
(define-constant ERR-STRING-TOO-SHORT (err u108))
(define-constant ERR-NUMBER-OUT-OF-RANGE (err u109))

;; Global counter variables for generating unique identifiers
(define-data-var flight-id-counter uint u1)
(define-data-var airline-id-counter uint u1)
(define-data-var listing-id-counter uint u1)
(define-data-var period-id-counter uint u1)
(define-data-var carbon-price-micro-stx uint u50)

;; Airline company registry storing all registered airline information
(define-map airline-registry
    { company-id: uint }
    {
        legal-name: (string-ascii 50),
        iata-code: (string-ascii 3),
        admin-address: principal,
        flight-count: uint,
        total-emissions-kg: uint,
        environmental-rating: uint,
        is-active: bool
    }
)

;; Flight records database storing detailed emissions data for each flight
(define-map flight-database
    { flight-id: uint }
    {
        operating-airline: uint,
        flight-designation: (string-ascii 10),
        departure-code: (string-ascii 4),
        arrival-code: (string-ascii 4),
        distance-km: uint,
        fuel-liters: uint,
        passenger-count: uint,
        co2-emissions-kg: uint,
        timestamp-block: uint,
        is-verified: bool
    }
)

;; Staff permissions mapping for airline employees authorized to perform actions
(define-map staff-permissions
    { company-id: uint, staff-address: principal }
    { has-access: bool }
)

;; Sustainability targets set by airlines for emission reduction goals
(define-map sustainability-targets
    { company-id: uint }
    {
        reduction-goal-percent: uint,
        target-year: uint,
        baseline-year: uint,
        baseline-emissions-kg: uint
    }
)

;; Carbon offset projects submitted by airlines for verification
(define-map offset-projects
    { company-id: uint, year: uint }
    {
        offset-amount-kg: uint,
        verification-proof: (buff 32),
        is-approved: bool
    }
)

;; Active marketplace listings for carbon credit trading
(define-map credit-listings
    { listing-id: uint }
    {
        seller-address: principal,
        seller-company: uint,
        available-credits: uint,
        price-per-credit: uint,
        expiration-block: uint,
        is-active: bool,
        proof-hash: (buff 32)
    }
)

;; Credit balances held by each airline company
(define-map credit-balances
    { company-id: uint }
    { balance: uint }
)

;; Regulatory compliance periods defined by authorities
(define-map compliance-periods
    { period-id: uint }
    {
        start-block: uint,
        end-block: uint,
        max-emissions-per-flight: uint,
        penalty-per-kg: uint
    }
)

;; Compliance assessments for airlines during specific periods
(define-map compliance-records
    { company-id: uint, period-id: uint }
    {
        total-emissions-kg: uint,
        emission-limit-kg: uint,
        excess-kg: uint,
        penalty-paid: uint,
        credits-used: uint,
        status: (string-ascii 20)
    }
)

;; Validates that a string is not empty
(define-private (is-valid-string (text (string-ascii 50)))
    (> (len text) u0)
)

;; Validates that a short string is not empty
(define-private (is-valid-short-string (text (string-ascii 10)))
    (> (len text) u0)
)

;; Validates airport code format (1-4 characters)
(define-private (is-valid-airport-code (code (string-ascii 4)))
    (and (> (len code) u0) (<= (len code) u4))
)

;; Validates IATA airline code format (exactly 3 characters)
(define-private (is-valid-iata-code (code (string-ascii 3)))
    (is-eq (len code) u3)
)

;; Validates that a number is positive
(define-private (is-positive (value uint))
    (> value u0)
)

;; Validates that a percentage is between 0 and 100
(define-private (is-valid-percentage (percent uint))
    (<= percent u100)
)

;; Checks if a company ID exists in the registry
(define-private (company-exists (id uint))
    (and (> id u0) (< id (var-get airline-id-counter)))
)

;; Checks if a flight record exists
(define-private (flight-exists (id uint))
    (and (> id u0) (< id (var-get flight-id-counter)))
)

;; Checks if a marketplace listing exists
(define-private (listing-exists (id uint))
    (and (> id u0) (< id (var-get listing-id-counter)))
)

;; Checks if a compliance period exists
(define-private (period-exists (id uint))
    (and (> id u0) (< id (var-get period-id-counter)))
)

;; Validates that principal is not the contract owner
(define-private (is-not-contract-admin (address principal))
    (not (is-eq address contract-admin))
)

;; Validates that principal address is valid
(define-private (is-valid-principal (address principal))
    (not (is-eq address 'SP000000000000000000002Q6VF78))
)

;; Calculates CO2 emissions per passenger
(define-private (compute-per-passenger-emissions (fuel uint) (passengers uint))
    (if (> passengers u0)
        (/ (* fuel u264) passengers)
        u0
    )
)

;; Calculates fuel efficiency as distance per liter
(define-private (compute-fuel-efficiency (distance uint) (fuel uint))
    (if (> fuel u0)
        (/ (* distance u100) fuel)
        u0
    )
)

;; Computes environmental performance score based on average emissions
(define-private (calculate-environmental-score (company uint))
    (let (
        (company-info (unwrap! (map-get? airline-registry {company-id: company}) u0))
        (flights (get flight-count company-info))
        (emissions (get total-emissions-kg company-info))
    )
    (if (> flights u0)
        (let ((avg-emissions (/ emissions flights)))
            (if (<= avg-emissions u5000)
                (- u100 (/ avg-emissions u100))
                u0
            )
        )
        u50
    ))
)

;; Verifies if a staff member has authorization for a company
(define-private (has-company-permission (company uint) (address principal))
    (let ((company-data (map-get? airline-registry {company-id: company})))
        (match company-data
            info (or 
                (is-eq (get admin-address info) address)
                (default-to false (get has-access (map-get? staff-permissions {company-id: company, staff-address: address})))
            )
            false
        )
    )
)

;; Retrieves airline company information
(define-read-only (get-airline-info (company uint))
    (map-get? airline-registry {company-id: company})
)

;; Retrieves flight emissions data
(define-read-only (get-flight-data (flight uint))
    (map-get? flight-database {flight-id: flight})
)

;; Retrieves marketplace listing details
(define-read-only (get-listing-info (listing uint))
    (map-get? credit-listings {listing-id: listing})
)

;; Retrieves company credit balance
(define-read-only (get-credit-balance (company uint))
    (default-to u0 (get balance (map-get? credit-balances {company-id: company})))
)

;; Retrieves compliance period information
(define-read-only (get-period-info (period uint))
    (map-get? compliance-periods {period-id: period})
)

;; Retrieves company compliance record
(define-read-only (get-compliance-record (company uint) (period uint))
    (map-get? compliance-records {company-id: company, period-id: period})
)

;; Retrieves company sustainability goals
(define-read-only (get-sustainability-goals (company uint))
    (map-get? sustainability-targets {company-id: company})
)

;; Retrieves verified offset project data
(define-read-only (get-offset-project (company uint) (year uint))
    (map-get? offset-projects {company-id: company, year: year})
)

;; Returns current flight counter value
(define-read-only (get-flight-counter)
    (var-get flight-id-counter)
)

;; Returns current airline counter value
(define-read-only (get-airline-counter)
    (var-get airline-id-counter)
)

;; Returns current carbon price
(define-read-only (get-carbon-price)
    (var-get carbon-price-micro-stx)
)

;; Estimates cost for given emissions amount
(define-read-only (estimate-emission-cost (emissions-kg uint))
    (* emissions-kg (var-get carbon-price-micro-stx))
)

;; Retrieves comprehensive metrics for a company
(define-read-only (get-company-metrics (company uint))
    (let ((company-data (map-get? airline-registry {company-id: company})))
        (match company-data
            info (some {
                avg-emissions-per-flight: (if (> (get flight-count info) u0)
                    (/ (get total-emissions-kg info) (get flight-count info))
                    u0
                ),
                environmental-score: (get environmental-rating info),
                total-flights: (get flight-count info),
                cumulative-emissions: (get total-emissions-kg info)
            })
            none
        )
    )
)

;; Registers a new airline company in the system
(define-public (register-airline (name (string-ascii 50)) (code (string-ascii 3)))
    (let ((new-id (var-get airline-id-counter)))
        (asserts! (is-valid-string name) ERR-STRING-TOO-SHORT)
        (asserts! (is-valid-iata-code code) ERR-STRING-TOO-SHORT)
        (asserts! (is-none (map-get? airline-registry {company-id: new-id})) ERR-ALREADY-EXISTS)
        
        (map-set airline-registry
            {company-id: new-id}
            {
                legal-name: name,
                iata-code: code,
                admin-address: tx-sender,
                flight-count: u0,
                total-emissions-kg: u0,
                environmental-rating: u50,
                is-active: true
            }
        )
        (var-set airline-id-counter (+ new-id u1))
        (ok new-id)
    )
)

;; Grants staff member access to company operations
(define-public (grant-staff-access (company uint) (staff-member principal))
    (let ((company-data (unwrap! (map-get? airline-registry {company-id: company}) ERR-DATA-NOT-FOUND)))
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-principal staff-member) ERR-INVALID-PARAMETERS)
        (asserts! (is-not-contract-admin staff-member) ERR-INVALID-PARAMETERS)
        (asserts! (is-eq (get admin-address company-data) tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set staff-permissions
            {company-id: company, staff-address: staff-member}
            {has-access: true}
        )
        (ok true)
    )
)

;; Revokes staff member access from company operations
(define-public (revoke-staff-access (company uint) (staff-member principal))
    (let ((company-data (unwrap! (map-get? airline-registry {company-id: company}) ERR-DATA-NOT-FOUND)))
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-principal staff-member) ERR-INVALID-PARAMETERS)
        (asserts! (is-eq (get admin-address company-data) tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-delete staff-permissions {company-id: company, staff-address: staff-member})
        (ok true)
    )
)

;; Deactivates an airline company
(define-public (deactivate-airline (company uint))
    (let ((company-data (unwrap! (map-get? airline-registry {company-id: company}) ERR-DATA-NOT-FOUND)))
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-eq (get admin-address company-data) tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set airline-registry
            {company-id: company}
            (merge company-data {is-active: false})
        )
        (ok true)
    )
)

;; Records emissions data for a completed flight
(define-public (record-flight 
    (airline uint) 
    (flight-number (string-ascii 10))
    (origin (string-ascii 4))
    (destination (string-ascii 4))
    (distance uint)
    (fuel uint)
    (passengers uint)
)
    (let (
        (new-flight-id (var-get flight-id-counter))
        (calculated-emissions (* fuel u264))
        (company-data (unwrap! (map-get? airline-registry {company-id: airline}) ERR-DATA-NOT-FOUND))
    )
        (asserts! (company-exists airline) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-short-string flight-number) ERR-STRING-TOO-SHORT)
        (asserts! (is-valid-airport-code origin) ERR-STRING-TOO-SHORT)
        (asserts! (is-valid-airport-code destination) ERR-STRING-TOO-SHORT)
        (asserts! (is-positive distance) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive fuel) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive passengers) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (has-company-permission airline tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set flight-database
            {flight-id: new-flight-id}
            {
                operating-airline: airline,
                flight-designation: flight-number,
                departure-code: origin,
                arrival-code: destination,
                distance-km: distance,
                fuel-liters: fuel,
                passenger-count: passengers,
                co2-emissions-kg: calculated-emissions,
                timestamp-block: block-height,
                is-verified: false
            }
        )
        
        (map-set airline-registry
            {company-id: airline}
            (merge company-data {
                flight-count: (+ (get flight-count company-data) u1),
                total-emissions-kg: (+ (get total-emissions-kg company-data) calculated-emissions),
                environmental-rating: (calculate-environmental-score airline)
            })
        )
        
        (var-set flight-id-counter (+ new-flight-id u1))
        (ok new-flight-id)
    )
)

;; Verifies a flight record as accurate
(define-public (verify-flight (flight uint))
    (let ((flight-data (unwrap! (map-get? flight-database {flight-id: flight}) ERR-DATA-NOT-FOUND)))
        (asserts! (flight-exists flight) ERR-INVALID-PARAMETERS)
        (asserts! (is-eq tx-sender contract-admin) ERR-NOT-AUTHORIZED)
        
        (map-set flight-database
            {flight-id: flight}
            (merge flight-data {is-verified: true})
        )
        (ok true)
    )
)

;; Sets sustainability targets for a company
(define-public (set-sustainability-goals 
    (company uint) 
    (reduction-percent uint) 
    (target uint)
    (baseline uint)
    (baseline-emissions uint)
)
    (begin
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-valid-percentage reduction-percent) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive target) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive baseline) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive baseline-emissions) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (> target baseline) ERR-INVALID-PARAMETERS)
        (asserts! (has-company-permission company tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set sustainability-targets
            {company-id: company}
            {
                reduction-goal-percent: reduction-percent,
                target-year: target,
                baseline-year: baseline,
                baseline-emissions-kg: baseline-emissions
            }
        )
        (ok true)
    )
)

;; Submits a carbon offset project for verification
(define-public (submit-offset-project 
    (company uint) 
    (year uint) 
    (offset-amount uint) 
    (proof (buff 32))
)
    (begin
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-positive year) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive offset-amount) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (> (len proof) u0) ERR-INVALID-PARAMETERS)
        (asserts! (has-company-permission company tx-sender) ERR-NOT-AUTHORIZED)
        
        (map-set offset-projects
            {company-id: company, year: year}
            {
                offset-amount-kg: offset-amount,
                verification-proof: proof,
                is-approved: false
            }
        )
        (ok true)
    )
)

;; Approves a verified offset project
(define-public (approve-offset-project (company uint) (year uint))
    (let ((project-data (unwrap! (map-get? offset-projects {company-id: company, year: year}) ERR-DATA-NOT-FOUND)))
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-positive year) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-eq tx-sender contract-admin) ERR-NOT-AUTHORIZED)
        
        (map-set offset-projects
            {company-id: company, year: year}
            (merge project-data {is-approved: true})
        )
        (ok true)
    )
)

;; Creates a new carbon credit listing in the marketplace
(define-public (create-credit-listing 
    (company uint) 
    (credits uint) 
    (price uint)
    (duration-blocks uint)
    (proof (buff 32))
)
    (let (
        (new-listing (var-get listing-id-counter))
        (current-balance (get-credit-balance company))
    )
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (is-positive credits) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive price) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive duration-blocks) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (> (len proof) u0) ERR-INVALID-PARAMETERS)
        (asserts! (has-company-permission company tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (>= current-balance credits) ERR-INSUFFICIENT-BALANCE)
        
        (map-set credit-listings
            {listing-id: new-listing}
            {
                seller-address: tx-sender,
                seller-company: company,
                available-credits: credits,
                price-per-credit: price,
                expiration-block: (+ block-height duration-blocks),
                is-active: true,
                proof-hash: proof
            }
        )
        
        (map-set credit-balances
            {company-id: company}
            {balance: (- current-balance credits)}
        )
        
        (var-set listing-id-counter (+ new-listing u1))
        (ok new-listing)
    )
)

;; Purchases carbon credits from a marketplace listing
(define-public (purchase-credits (listing uint) (amount uint) (buyer-company uint))
    (let (
        (listing-data (unwrap! (map-get? credit-listings {listing-id: listing}) ERR-DATA-NOT-FOUND))
        (total-price (* amount (get price-per-credit listing-data)))
        (buyer-balance (get-credit-balance buyer-company))
    )
        (asserts! (listing-exists listing) ERR-INVALID-PARAMETERS)
        (asserts! (is-positive amount) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (company-exists buyer-company) ERR-INVALID-PARAMETERS)
        (asserts! (has-company-permission buyer-company tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (get is-active listing-data) ERR-INVALID-PARAMETERS)
        (asserts! (< block-height (get expiration-block listing-data)) ERR-OFFER-EXPIRED)
        (asserts! (>= (get available-credits listing-data) amount) ERR-INSUFFICIENT-BALANCE)
        
        (try! (stx-transfer? total-price tx-sender (get seller-address listing-data)))
        
        (map-set credit-listings
            {listing-id: listing}
            (merge listing-data {
                available-credits: (- (get available-credits listing-data) amount),
                is-active: (> (- (get available-credits listing-data) amount) u0)
            })
        )
        
        (map-set credit-balances
            {company-id: buyer-company}
            {balance: (+ buyer-balance amount)}
        )
        
        (ok true)
    )
)

;; Establishes a new regulatory compliance period
(define-public (create-compliance-period 
    (duration uint)
    (max-emissions uint)
    (penalty uint)
)
    (let ((new-period (var-get period-id-counter)))
        (asserts! (is-positive duration) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive max-emissions) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-positive penalty) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-eq tx-sender contract-admin) ERR-NOT-AUTHORIZED)
        
        (map-set compliance-periods
            {period-id: new-period}
            {
                start-block: block-height,
                end-block: (+ block-height duration),
                max-emissions-per-flight: max-emissions,
                penalty-per-kg: penalty
            }
        )
        
        (var-set period-id-counter (+ new-period u1))
        (ok new-period)
    )
)

;; Assesses company compliance for a specific period
(define-public (assess-compliance (company uint) (period uint))
    (let (
        (period-data (unwrap! (map-get? compliance-periods {period-id: period}) ERR-DATA-NOT-FOUND))
        (company-data (unwrap! (map-get? airline-registry {company-id: company}) ERR-DATA-NOT-FOUND))
        (limit (* (get flight-count company-data) (get max-emissions-per-flight period-data)))
        (excess (if (> (get total-emissions-kg company-data) limit)
            (- (get total-emissions-kg company-data) limit)
            u0
        ))
        (penalty (* excess (get penalty-per-kg period-data)))
        (status (if (is-eq excess u0) "compliant" "non-compliant"))
    )
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (period-exists period) ERR-INVALID-PARAMETERS)
        
        (map-set compliance-records
            {company-id: company, period-id: period}
            {
                total-emissions-kg: (get total-emissions-kg company-data),
                emission-limit-kg: limit,
                excess-kg: excess,
                penalty-paid: u0,
                credits-used: u0,
                status: status
            }
        )
        
        (ok {
            excess-emissions: excess,
            penalty-amount: penalty,
            compliance-status: status
        })
    )
)

;; Pays regulatory penalty for non-compliance
(define-public (pay-compliance-penalty (company uint) (period uint))
    (let (
        (record (unwrap! (map-get? compliance-records {company-id: company, period-id: period}) ERR-DATA-NOT-FOUND))
        (period-data (unwrap! (map-get? compliance-periods {period-id: period}) ERR-DATA-NOT-FOUND))
        (penalty (* (get excess-kg record) (get penalty-per-kg period-data)))
    )
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (period-exists period) ERR-INVALID-PARAMETERS)
        (asserts! (has-company-permission company tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (get excess-kg record) u0) ERR-INVALID-STATUS)
        
        (try! (stx-transfer? penalty tx-sender contract-admin))
        
        (map-set compliance-records
            {company-id: company, period-id: period}
            (merge record {
                penalty-paid: penalty,
                status: "compliant"
            })
        )
        
        (ok true)
    )
)

;; Applies carbon credits to offset excess emissions
(define-public (apply-credits-to-compliance (company uint) (period uint) (credits uint))
    (let (
        (record (unwrap! (map-get? compliance-records {company-id: company, period-id: period}) ERR-DATA-NOT-FOUND))
        (balance (get-credit-balance company))
        (remaining (- (get excess-kg record) credits))
    )
        (asserts! (company-exists company) ERR-INVALID-PARAMETERS)
        (asserts! (period-exists period) ERR-INVALID-PARAMETERS)
        (asserts! (is-positive credits) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (has-company-permission company tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (>= balance credits) ERR-INSUFFICIENT-BALANCE)
        (asserts! (<= credits (get excess-kg record)) ERR-INVALID-PARAMETERS)
        
        (map-set credit-balances
            {company-id: company}
            {balance: (- balance credits)}
        )
        
        (map-set compliance-records
            {company-id: company, period-id: period}
            (merge record {
                excess-kg: remaining,
                credits-used: (+ (get credits-used record) credits),
                status: (if (is-eq remaining u0) "compliant" "non-compliant")
            })
        )
        
        (ok true)
    )
)

;; Updates the carbon pricing rate
(define-public (update-carbon-price (new-price uint))
    (begin
        (asserts! (is-positive new-price) ERR-NUMBER-OUT-OF-RANGE)
        (asserts! (is-eq tx-sender contract-admin) ERR-NOT-AUTHORIZED)
        (var-set carbon-price-micro-stx new-price)
        (ok true)
    )
)