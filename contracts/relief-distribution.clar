;; title: relief-distribution
;; version: 1.0.0
;; summary: Manages donor funds and executes automated relief payments for earthquake victims
;; description: Relief Distribution contract handles fund collection, allocation, and distribution
;;              to affected regions based on earthquake oracle triggers

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INSUFFICIENT-FUNDS (err u201))
(define-constant ERR-INVALID-AMOUNT (err u202))
(define-constant ERR-DISTRIBUTION-NOT-FOUND (err u203))
(define-constant ERR-ALREADY-CLAIMED (err u204))
(define-constant ERR-SYSTEM-PAUSED (err u205))
(define-constant ERR-INVALID-RECIPIENT (err u206))
(define-constant ERR-DISTRIBUTION-EXPIRED (err u207))
(define-constant ERR-ZERO-BALANCE (err u208))
(define-constant ERR-INVALID-MULTIPLIER (err u209))
(define-constant ERR-DONOR-NOT-FOUND (err u210))

;; Fund allocation constants
(define-constant MIN-DONATION u1000000) ;; 1 STX minimum donation
(define-constant BASE-RELIEF-AMOUNT u10000000) ;; 10 STX base relief amount
(define-constant MAGNITUDE-MULTIPLIER u2000000) ;; 2 STX per magnitude point above threshold
(define-constant ADMIN-FEE-BASIS-POINTS u250) ;; 2.5% admin fee
(define-constant MAX-RELIEF-PER-EVENT u100000000) ;; 100 STX max per event
(define-constant DISTRIBUTION-EXPIRY-BLOCKS u1440) ;; ~24 hours (assuming 1 minute blocks)

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var system-paused bool false)
(define-data-var total-donations uint u0)
(define-data-var total-distributed uint u0)
(define-data-var admin-fee-collected uint u0)
(define-data-var distribution-counter uint u0)
(define-data-var emergency-fund-balance uint u0)

;; Data Maps
;; Donor tracking
(define-map donors principal {
    total-donated: uint,
    donation-count: uint,
    first-donation: uint,
    last-donation: uint,
    is-active: bool
})

;; Individual donation records
(define-map donation-history uint {
    donor: principal,
    amount: uint,
    timestamp: uint,
    block-height: uint
})

;; Relief distribution records
(define-map relief-distributions uint {
    earthquake-id: uint,
    region-hash: (string-ascii 64),
    magnitude: uint,
    relief-amount: uint,
    recipient: principal,
    distributed-at: uint,
    claimed: bool,
    expires-at: uint,
    admin-fee: uint
})

;; Regional fund allocation
(define-map regional-funds (string-ascii 64) {
    total-allocated: uint,
    total-distributed: uint,
    pending-distributions: uint,
    last-distribution: uint
})

;; Emergency fund contributors (for governance)
(define-map emergency-contributors principal {
    contribution: uint,
    voting-power: uint,
    last-vote: uint
})

;; Read-Only Functions

;; Get contract admin
(define-read-only (get-admin)
    (var-get contract-admin)
)

;; Check if system is paused
(define-read-only (is-system-paused)
    (var-get system-paused)
)

;; Get total donations
(define-read-only (get-total-donations)
    (var-get total-donations)
)

;; Get total distributed
(define-read-only (get-total-distributed)
    (var-get total-distributed)
)

;; Get admin fee collected
(define-read-only (get-admin-fee-collected)
    (var-get admin-fee-collected)
)

;; Get emergency fund balance
(define-read-only (get-emergency-fund-balance)
    (var-get emergency-fund-balance)
)

;; Get distribution counter
(define-read-only (get-distribution-counter)
    (var-get distribution-counter)
)

;; Get available fund balance
(define-read-only (get-available-balance)
    (- (stx-get-balance (as-contract tx-sender)) (var-get admin-fee-collected))
)

;; Get donor information
(define-read-only (get-donor-info (donor principal))
    (map-get? donors donor)
)

;; Get donation record
(define-read-only (get-donation-record (donation-id uint))
    (map-get? donation-history donation-id)
)

;; Get relief distribution info
(define-read-only (get-relief-distribution (distribution-id uint))
    (map-get? relief-distributions distribution-id)
)

;; Get regional fund info
(define-read-only (get-regional-funds (region-hash (string-ascii 64)))
    (map-get? regional-funds region-hash)
)

;; Calculate relief amount based on magnitude
(define-read-only (calculate-relief-amount (magnitude uint))
    (let (
        (magnitude-bonus (* (- magnitude u550) MAGNITUDE-MULTIPLIER))
        (total-amount (+ BASE-RELIEF-AMOUNT magnitude-bonus))
    )
        (if (> total-amount MAX-RELIEF-PER-EVENT)
            MAX-RELIEF-PER-EVENT
            total-amount
        )
    )
)

;; Calculate admin fee
(define-read-only (calculate-admin-fee (amount uint))
    (/ (* amount ADMIN-FEE-BASIS-POINTS) u10000)
)

;; Check if distribution is expired
(define-read-only (is-distribution-expired (distribution-id uint))
    (match (map-get? relief-distributions distribution-id)
        distribution-data (> burn-block-height (get expires-at distribution-data))
        false
    )
)

;; Private Functions

;; Update donor statistics
(define-private (update-donor-stats (donor principal) (amount uint) (donation-id uint))
    (let (
        (current-stats (default-to 
            { total-donated: u0, donation-count: u0, first-donation: u0, last-donation: u0, is-active: false }
            (map-get? donors donor)
        ))
        (is-first-donation (is-eq (get donation-count current-stats) u0))
    )
        (map-set donors donor {
            total-donated: (+ (get total-donated current-stats) amount),
            donation-count: (+ (get donation-count current-stats) u1),
            first-donation: (if is-first-donation donation-id (get first-donation current-stats)),
            last-donation: donation-id,
            is-active: true
        })
    )
)

;; Update regional fund statistics
(define-private (update-regional-fund-stats (region-hash (string-ascii 64)) (amount uint))
    (let (
        (current-stats (default-to 
            { total-allocated: u0, total-distributed: u0, pending-distributions: u0, last-distribution: u0 }
            (map-get? regional-funds region-hash)
        ))
    )
        (map-set regional-funds region-hash {
            total-allocated: (+ (get total-allocated current-stats) amount),
            total-distributed: (get total-distributed current-stats),
            pending-distributions: (+ (get pending-distributions current-stats) u1),
            last-distribution: (get last-distribution current-stats)
        })
    )
)

;; Record donation transaction
(define-private (record-donation (donor principal) (amount uint))
    (let (
        (donation-id (+ (var-get total-donations) u1))
    )
        (map-set donation-history donation-id {
            donor: donor,
            amount: amount,
            timestamp: burn-block-height,
            block-height: burn-block-height
        })
        (update-donor-stats donor amount donation-id)
        donation-id
    )
)

;; Public Functions

;; Donate funds to the relief pool
(define-public (donate)
    (let (
        (donation-amount (stx-get-balance tx-sender))
    )
        ;; Validations
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (>= donation-amount MIN-DONATION) ERR-INVALID-AMOUNT)
        
        ;; Transfer donation to contract
        (try! (stx-transfer? donation-amount tx-sender (as-contract tx-sender)))
        
        ;; Record donation
        (let (
            (donation-id (record-donation tx-sender donation-amount))
        )
            ;; Update totals
            (var-set total-donations (+ (var-get total-donations) donation-amount))
            
            (ok { donation-id: donation-id, amount: donation-amount })
        )
    )
)

;; Make a specific donation amount
(define-public (donate-amount (amount uint))
    (begin
        ;; Validations
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (>= amount MIN-DONATION) ERR-INVALID-AMOUNT)
        
        ;; Transfer donation to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Record donation
        (let (
            (donation-id (record-donation tx-sender amount))
        )
            ;; Update totals
            (var-set total-donations (+ (var-get total-donations) amount))
            
            (ok { donation-id: donation-id, amount: amount })
        )
    )
)

;; Distribute relief funds (called by oracle or admin)
(define-public (distribute-relief 
    (earthquake-id uint) 
    (region-hash (string-ascii 64)) 
    (magnitude uint) 
    (recipient principal)
)
    (let (
        (relief-amount (calculate-relief-amount magnitude))
        (admin-fee (calculate-admin-fee relief-amount))
        (total-required (+ relief-amount admin-fee))
        (distribution-id (+ (var-get distribution-counter) u1))
        (expires-at (+ burn-block-height DISTRIBUTION-EXPIRY-BLOCKS))
    )
        ;; Validations
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (>= (get-available-balance) total-required) ERR-INSUFFICIENT-FUNDS)
        (asserts! (not (is-eq recipient (as-contract tx-sender))) ERR-INVALID-RECIPIENT)
        
        ;; Create distribution record
        (map-set relief-distributions distribution-id {
            earthquake-id: earthquake-id,
            region-hash: region-hash,
            magnitude: magnitude,
            relief-amount: relief-amount,
            recipient: recipient,
            distributed-at: burn-block-height,
            claimed: false,
            expires-at: expires-at,
            admin-fee: admin-fee
        })
        
        ;; Update statistics
        (var-set distribution-counter distribution-id)
        (update-regional-fund-stats region-hash relief-amount)
        
        (ok { distribution-id: distribution-id, amount: relief-amount, recipient: recipient, expires-at: expires-at })
    )
)

;; Claim relief distribution
(define-public (claim-relief (distribution-id uint))
    (let (
        (distribution-data (unwrap! (map-get? relief-distributions distribution-id) ERR-DISTRIBUTION-NOT-FOUND))
        (relief-amount (get relief-amount distribution-data))
        (admin-fee (get admin-fee distribution-data))
    )
        ;; Validations
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (is-eq tx-sender (get recipient distribution-data)) ERR-UNAUTHORIZED)
        (asserts! (not (get claimed distribution-data)) ERR-ALREADY-CLAIMED)
        (asserts! (<= burn-block-height (get expires-at distribution-data)) ERR-DISTRIBUTION-EXPIRED)
        
        ;; Transfer relief funds
        (try! (as-contract (stx-transfer? relief-amount tx-sender (get recipient distribution-data))))
        
        ;; Update admin fee collection
        (var-set admin-fee-collected (+ (var-get admin-fee-collected) admin-fee))
        
        ;; Mark as claimed
        (map-set relief-distributions distribution-id 
            (merge distribution-data { claimed: true })
        )
        
        ;; Update totals
        (var-set total-distributed (+ (var-get total-distributed) relief-amount))
        
        ;; Update regional statistics
        (let (
            (region-stats (unwrap! (map-get? regional-funds (get region-hash distribution-data)) ERR-DISTRIBUTION-NOT-FOUND))
        )
            (map-set regional-funds (get region-hash distribution-data) {
                total-allocated: (get total-allocated region-stats),
                total-distributed: (+ (get total-distributed region-stats) relief-amount),
                pending-distributions: (- (get pending-distributions region-stats) u1),
                last-distribution: distribution-id
            })
        )
        
        (ok { amount-claimed: relief-amount })
    )
)

;; Withdraw admin fees (admin only)
(define-public (withdraw-admin-fees)
    (let (
        (fee-amount (var-get admin-fee-collected))
    )
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (asserts! (> fee-amount u0) ERR-ZERO-BALANCE)
        
        ;; Transfer fees to admin
        (try! (as-contract (stx-transfer? fee-amount tx-sender (var-get contract-admin))))
        
        ;; Reset fee counter
        (var-set admin-fee-collected u0)
        
        (ok { amount-withdrawn: fee-amount })
    )
)

;; Emergency fund withdrawal (admin only)
(define-public (emergency-withdrawal (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (>= (get-available-balance) amount) ERR-INSUFFICIENT-FUNDS)
        
        ;; Transfer emergency funds
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        
        (ok { amount: amount, recipient: recipient })
    )
)

;; Pause/unpause system (admin only)
(define-public (set-system-pause (paused bool))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (var-set system-paused paused)
        (ok true)
    )
)

;; Transfer admin role
(define-public (transfer-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (var-set contract-admin new-admin)
        (ok true)
    )
)
