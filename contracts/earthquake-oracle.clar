;; title: earthquake-oracle
;; version: 1.0.0
;; summary: Manages seismic data ingestion, validation, and triggers relief distribution
;; description: Earthquake Oracle smart contract that processes seismic data from authorized sources
;;              and automatically triggers relief distribution when earthquake magnitude thresholds are met

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-MAGNITUDE (err u101))
(define-constant ERR-INVALID-COORDINATES (err u102))
(define-constant ERR-EARTHQUAKE-EXISTS (err u103))
(define-constant ERR-ORACLE-NOT-FOUND (err u104))
(define-constant ERR-ORACLE-ALREADY-EXISTS (err u105))
(define-constant ERR-SYSTEM-PAUSED (err u106))
(define-constant ERR-INVALID-THRESHOLD (err u107))
(define-constant ERR-NO-RELIEF-NEEDED (err u108))

;; Minimum magnitude that triggers relief (5.5 on Richter scale)
(define-constant RELIEF-MAGNITUDE-THRESHOLD u550) ;; Scaled by 100
(define-constant MAX-MAGNITUDE u900) ;; 9.0 scaled by 100
(define-constant MIN-MAGNITUDE u100) ;; 1.0 scaled by 100
(define-constant MAX-LATITUDE u9000) ;; 90.0 degrees scaled by 100
(define-constant MAX-LONGITUDE u18000) ;; 180.0 degrees scaled by 100

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var system-paused bool false)
(define-data-var relief-threshold uint RELIEF-MAGNITUDE-THRESHOLD)
(define-data-var earthquake-counter uint u0)
(define-data-var total-relief-events uint u0)

;; Data Maps
;; Authorized oracle operators
(define-map authorized-oracles principal {
    is-active: bool,
    registered-at: uint,
    total-submissions: uint,
    last-submission: uint
})

;; Earthquake data records
(define-map earthquake-events uint {
    magnitude: uint, ;; Scaled by 100 (e.g., 650 = 6.5)
    latitude: int,   ;; Scaled by 100 (-9000 to 9000)
    longitude: int,  ;; Scaled by 100 (-18000 to 18000)
    timestamp: uint,
    oracle: principal,
    relief-triggered: bool,
    region-hash: (string-ascii 64)
})

;; Regional earthquake tracking
(define-map regional-activity (string-ascii 64) {
    last-earthquake: uint,
    total-earthquakes: uint,
    total-relief-events: uint,
    highest-magnitude: uint
})

;; Relief trigger log
(define-map relief-triggers uint {
    earthquake-id: uint,
    triggered-at: uint,
    magnitude: uint,
    region-hash: (string-ascii 64)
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

;; Get current relief threshold
(define-read-only (get-relief-threshold)
    (var-get relief-threshold)
)

;; Get earthquake counter
(define-read-only (get-earthquake-counter)
    (var-get earthquake-counter)
)

;; Get total relief events
(define-read-only (get-total-relief-events)
    (var-get total-relief-events)
)

;; Check if oracle is authorized
(define-read-only (is-oracle-authorized (oracle principal))
    (match (map-get? authorized-oracles oracle)
        oracle-data (get is-active oracle-data)
        false
    )
)

;; Get oracle information
(define-read-only (get-oracle-info (oracle principal))
    (map-get? authorized-oracles oracle)
)

;; Get earthquake event data
(define-read-only (get-earthquake-event (event-id uint))
    (map-get? earthquake-events event-id)
)

;; Get regional activity data
(define-read-only (get-regional-activity (region-hash (string-ascii 64)))
    (map-get? regional-activity region-hash)
)

;; Get relief trigger information
(define-read-only (get-relief-trigger (trigger-id uint))
    (map-get? relief-triggers trigger-id)
)

;; Check if magnitude triggers relief
(define-read-only (should-trigger-relief (magnitude uint))
    (>= magnitude (var-get relief-threshold))
)

;; Generate region hash from coordinates (simplified for demo)
(define-read-only (generate-region-hash (latitude int) (longitude int))
    ;; Simple static region identifier for demonstration
    "global-region"
)

;; Private Functions

;; Validate earthquake magnitude
(define-private (is-valid-magnitude (magnitude uint))
    (and (>= magnitude MIN-MAGNITUDE) (<= magnitude MAX-MAGNITUDE))
)

;; Validate coordinates
(define-private (is-valid-coordinates (latitude int) (longitude int))
    (and 
        (and (>= latitude (- 0 (to-int MAX-LATITUDE))) (<= latitude (to-int MAX-LATITUDE)))
        (and (>= longitude (- 0 (to-int MAX-LONGITUDE))) (<= longitude (to-int MAX-LONGITUDE)))
    )
)

;; Update regional statistics
(define-private (update-regional-stats (region-hash (string-ascii 64)) (magnitude uint) (event-id uint))
    (let (
        (current-stats (default-to 
            { last-earthquake: u0, total-earthquakes: u0, total-relief-events: u0, highest-magnitude: u0 }
            (map-get? regional-activity region-hash)
        ))
    )
        (map-set regional-activity region-hash {
            last-earthquake: event-id,
            total-earthquakes: (+ (get total-earthquakes current-stats) u1),
            total-relief-events: (get total-relief-events current-stats),
            highest-magnitude: (if (> magnitude (get highest-magnitude current-stats)) 
                                magnitude 
                                (get highest-magnitude current-stats))
        })
    )
)

;; Update oracle statistics
(define-private (update-oracle-stats (oracle principal))
    (let (
        (current-stats (unwrap! (map-get? authorized-oracles oracle) false))
    )
        (map-set authorized-oracles oracle {
            is-active: (get is-active current-stats),
            registered-at: (get registered-at current-stats),
            total-submissions: (+ (get total-submissions current-stats) u1),
            last-submission: burn-block-height
        })
        true
    )
)

;; Public Functions

;; Add authorized oracle
(define-public (add-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (asserts! (is-none (map-get? authorized-oracles oracle)) ERR-ORACLE-ALREADY-EXISTS)
        (map-set authorized-oracles oracle {
            is-active: true,
            registered-at: burn-block-height,
            total-submissions: u0,
            last-submission: u0
        })
        (ok true)
    )
)

;; Remove oracle authorization
(define-public (deactivate-oracle (oracle principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (asserts! (is-some (map-get? authorized-oracles oracle)) ERR-ORACLE-NOT-FOUND)
        (map-set authorized-oracles oracle {
            is-active: false,
            registered-at: burn-block-height,
            total-submissions: u0,
            last-submission: u0
        })
        (ok true)
    )
)

;; Set relief magnitude threshold
(define-public (set-relief-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (asserts! (and (>= new-threshold MIN-MAGNITUDE) (<= new-threshold MAX-MAGNITUDE)) ERR-INVALID-THRESHOLD)
        (var-set relief-threshold new-threshold)
        (ok true)
    )
)

;; Pause/unpause system
(define-public (set-system-pause (paused bool))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-admin)) ERR-UNAUTHORIZED)
        (var-set system-paused paused)
        (ok true)
    )
)

;; Submit earthquake data (main function)
(define-public (submit-earthquake-data 
    (magnitude uint) 
    (latitude int) 
    (longitude int)
)
    (let (
        (event-id (+ (var-get earthquake-counter) u1))
        (region-hash (generate-region-hash latitude longitude))
        (should-trigger (should-trigger-relief magnitude))
    )
        ;; Input validations
        (asserts! (not (var-get system-paused)) ERR-SYSTEM-PAUSED)
        (asserts! (is-oracle-authorized tx-sender) ERR-UNAUTHORIZED)
        (asserts! (is-valid-magnitude magnitude) ERR-INVALID-MAGNITUDE)
        (asserts! (is-valid-coordinates latitude longitude) ERR-INVALID-COORDINATES)
        
        ;; Store earthquake data
        (map-set earthquake-events event-id {
            magnitude: magnitude,
            latitude: latitude,
            longitude: longitude,
            timestamp: burn-block-height,
            oracle: tx-sender,
            relief-triggered: should-trigger,
            region-hash: region-hash
        })
        
        ;; Update counters and statistics
        (var-set earthquake-counter event-id)
        (update-regional-stats region-hash magnitude event-id)
        (update-oracle-stats tx-sender)
        
        ;; Trigger relief if threshold is met
        (if should-trigger
            (begin
                (var-set total-relief-events (+ (var-get total-relief-events) u1))
                (map-set relief-triggers (var-get total-relief-events) {
                    earthquake-id: event-id,
                    triggered-at: burn-block-height,
                    magnitude: magnitude,
                    region-hash: region-hash
                })
                ;; Update regional relief count
                (let (
                    (current-stats (unwrap! (map-get? regional-activity region-hash) ERR-NO-RELIEF-NEEDED))
                )
                    (map-set regional-activity region-hash {
                        last-earthquake: (get last-earthquake current-stats),
                        total-earthquakes: (get total-earthquakes current-stats),
                        total-relief-events: (+ (get total-relief-events current-stats) u1),
                        highest-magnitude: (get highest-magnitude current-stats)
                    })
                )
                (ok { event-id: event-id, relief-triggered: true, trigger-id: (var-get total-relief-events) })
            )
            (ok { event-id: event-id, relief-triggered: false, trigger-id: u0 })
        )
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
