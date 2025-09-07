;; Shipment Tracker Smart Contract
;; Records product movement across supply chain checkpoints with real-time tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-input (err u204))
(define-constant err-shipment-completed (err u205))
(define-constant err-invalid-status (err u206))

;; Data Variables
(define-data-var shipment-id-nonce uint u0)
(define-data-var checkpoint-id-nonce uint u0)
(define-data-var total-shipments uint u0)

;; Data Maps
(define-map shipments
    { shipment-id: uint }
    {
        product-id: uint,
        origin: (string-ascii 50),
        destination: (string-ascii 50),
        carrier: principal,
        created-by: principal,
        created-at: uint,
        estimated-delivery: uint,
        actual-delivery: (optional uint),
        status: (string-ascii 20),
        priority: (string-ascii 10),
        temperature-controlled: bool,
        fragile: bool,
        insured-value: uint,
        tracking-code: (string-ascii 30)
    }
)

(define-map checkpoints
    { checkpoint-id: uint }
    {
        shipment-id: uint,
        location: (string-ascii 50),
        timestamp: uint,
        status: (string-ascii 20),
        handler: principal,
        notes: (string-ascii 200),
        temperature: (optional int),
        humidity: (optional uint),
        coordinates: (optional (string-ascii 30)),
        verified: bool
    }
)

(define-map shipment-checkpoints
    { shipment-id: uint, checkpoint-index: uint }
    { checkpoint-id: uint }
)

(define-map shipment-checkpoint-count
    { shipment-id: uint }
    { count: uint }
)

(define-map authorized-carriers
    { carrier: principal }
    { authorized: bool, registered-at: uint, rating: uint }
)

(define-map carrier-shipments
    { carrier: principal, shipment-index: uint }
    { shipment-id: uint }
)

(define-map carrier-shipment-count
    { carrier: principal }
    { count: uint }
)

(define-map product-shipments
    { product-id: uint, shipment-index: uint }
    { shipment-id: uint }
)

(define-map product-shipment-count
    { product-id: uint }
    { count: uint }
)

;; Authorization Functions
(define-public (authorize-carrier (carrier principal) (initial-rating uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= initial-rating u5) err-invalid-input)
        (map-set authorized-carriers
            { carrier: carrier }
            { authorized: true, registered-at: stacks-block-height, rating: initial-rating }
        )
        (ok true)
    )
)

(define-public (revoke-carrier (carrier principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-carriers
            { carrier: carrier }
            { authorized: false, registered-at: stacks-block-height, rating: u0 }
        )
        (ok true)
    )
)

(define-public (update-carrier-rating (carrier principal) (new-rating uint))
    (let
        (
            (carrier-info (unwrap! (map-get? authorized-carriers { carrier: carrier }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-rating u5) err-invalid-input)
        
        (map-set authorized-carriers
            { carrier: carrier }
            (merge carrier-info { rating: new-rating })
        )
        
        (ok true)
    )
)

;; Shipment Creation
(define-public (create-shipment
    (product-id uint)
    (origin (string-ascii 50))
    (destination (string-ascii 50))
    (carrier principal)
    (estimated-delivery uint)
    (priority (string-ascii 10))
    (temperature-controlled bool)
    (fragile bool)
    (insured-value uint)
    (tracking-code (string-ascii 30))
)
    (let
        (
            (new-shipment-id (+ (var-get shipment-id-nonce) u1))
            (carrier-count (default-to u0 (get count (map-get? carrier-shipment-count { carrier: carrier }))))
            (product-count (default-to u0 (get count (map-get? product-shipment-count { product-id: product-id }))))
        )
        (asserts! (> (len origin) u0) err-invalid-input)
        (asserts! (> (len destination) u0) err-invalid-input)
        (asserts! (> (len tracking-code) u0) err-invalid-input)
        (asserts! (> estimated-delivery stacks-block-height) err-invalid-input)
        (asserts! (is-authorized-carrier carrier) err-unauthorized)
        
        ;; Create the shipment
        (map-set shipments
            { shipment-id: new-shipment-id }
            {
                product-id: product-id,
                origin: origin,
                destination: destination,
                carrier: carrier,
                created-by: tx-sender,
                created-at: stacks-block-height,
                estimated-delivery: estimated-delivery,
                actual-delivery: none,
                status: "created",
                priority: priority,
                temperature-controlled: temperature-controlled,
                fragile: fragile,
                insured-value: insured-value,
                tracking-code: tracking-code
            }
        )
        
        ;; Update carrier tracking
        (map-set carrier-shipments
            { carrier: carrier, shipment-index: carrier-count }
            { shipment-id: new-shipment-id }
        )
        
        (map-set carrier-shipment-count
            { carrier: carrier }
            { count: (+ carrier-count u1) }
        )
        
        ;; Update product tracking
        (map-set product-shipments
            { product-id: product-id, shipment-index: product-count }
            { shipment-id: new-shipment-id }
        )
        
        (map-set product-shipment-count
            { product-id: product-id }
            { count: (+ product-count u1) }
        )
        
        ;; Initialize checkpoint count
        (map-set shipment-checkpoint-count
            { shipment-id: new-shipment-id }
            { count: u0 }
        )
        
        ;; Update global counters
        (var-set shipment-id-nonce new-shipment-id)
        (var-set total-shipments (+ (var-get total-shipments) u1))
        
        (ok new-shipment-id)
    )
)

;; Checkpoint Management
(define-public (add-checkpoint
    (shipment-id uint)
    (location (string-ascii 50))
    (status (string-ascii 20))
    (notes (string-ascii 200))
    (temperature (optional int))
    (humidity (optional uint))
    (coordinates (optional (string-ascii 30)))
)
    (let
        (
            (shipment-info (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
            (new-checkpoint-id (+ (var-get checkpoint-id-nonce) u1))
            (checkpoint-count (default-to u0 (get count (map-get? shipment-checkpoint-count { shipment-id: shipment-id }))))
        )
        (asserts! (or (is-eq tx-sender (get carrier shipment-info))
                     (is-eq tx-sender (get created-by shipment-info))
                     (is-eq tx-sender contract-owner)) err-unauthorized)
        (asserts! (not (is-eq (get status shipment-info) "delivered")) err-shipment-completed)
        (asserts! (> (len location) u0) err-invalid-input)
        (asserts! (> (len status) u0) err-invalid-input)
        
        ;; Create checkpoint
        (map-set checkpoints
            { checkpoint-id: new-checkpoint-id }
            {
                shipment-id: shipment-id,
                location: location,
                timestamp: stacks-block-height,
                status: status,
                handler: tx-sender,
                notes: notes,
                temperature: temperature,
                humidity: humidity,
                coordinates: coordinates,
                verified: true
            }
        )
        
        ;; Link checkpoint to shipment
        (map-set shipment-checkpoints
            { shipment-id: shipment-id, checkpoint-index: checkpoint-count }
            { checkpoint-id: new-checkpoint-id }
        )
        
        ;; Update checkpoint count
        (map-set shipment-checkpoint-count
            { shipment-id: shipment-id }
            { count: (+ checkpoint-count u1) }
        )
        
        ;; Update shipment status if delivered
        (if (is-eq status "delivered")
            (map-set shipments
                { shipment-id: shipment-id }
                (merge shipment-info { 
                    status: "delivered",
                    actual-delivery: (some stacks-block-height)
                })
            )
            (map-set shipments
                { shipment-id: shipment-id }
                (merge shipment-info { status: status })
            )
        )
        
        ;; Update global checkpoint counter
        (var-set checkpoint-id-nonce new-checkpoint-id)
        
        (ok new-checkpoint-id)
    )
)

;; Status Updates
(define-public (update-shipment-status
    (shipment-id uint)
    (new-status (string-ascii 20))
)
    (let
        (
            (shipment-info (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get carrier shipment-info))
                     (is-eq tx-sender (get created-by shipment-info))
                     (is-eq tx-sender contract-owner)) err-unauthorized)
        (asserts! (not (is-eq (get status shipment-info) "delivered")) err-shipment-completed)
        
        (map-set shipments
            { shipment-id: shipment-id }
            (merge shipment-info { status: new-status })
        )
        
        (ok true)
    )
)

;; Emergency Functions
(define-public (report-shipment-issue
    (shipment-id uint)
    (issue-description (string-ascii 200))
)
    (let
        (
            (shipment-info (unwrap! (map-get? shipments { shipment-id: shipment-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender (get carrier shipment-info))
                     (is-eq tx-sender (get created-by shipment-info))) err-unauthorized)
        
        ;; Add emergency checkpoint
        (try! (add-checkpoint shipment-id "EMERGENCY" "issue_reported" issue-description none none none))
        
        ;; Update shipment status
        (map-set shipments
            { shipment-id: shipment-id }
            (merge shipment-info { status: "issue_reported" })
        )
        
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-shipment-info (shipment-id uint))
    (map-get? shipments { shipment-id: shipment-id })
)

(define-read-only (get-checkpoint-info (checkpoint-id uint))
    (map-get? checkpoints { checkpoint-id: checkpoint-id })
)

(define-read-only (get-shipment-checkpoint (shipment-id uint) (checkpoint-index uint))
    (map-get? shipment-checkpoints { shipment-id: shipment-id, checkpoint-index: checkpoint-index })
)

(define-read-only (get-shipment-checkpoint-count (shipment-id uint))
    (default-to u0 (get count (map-get? shipment-checkpoint-count { shipment-id: shipment-id })))
)

(define-read-only (is-authorized-carrier (carrier principal))
    (default-to false (get authorized (map-get? authorized-carriers { carrier: carrier })))
)

(define-read-only (get-carrier-info (carrier principal))
    (map-get? authorized-carriers { carrier: carrier })
)

(define-read-only (get-carrier-shipments (carrier principal) (shipment-index uint))
    (map-get? carrier-shipments { carrier: carrier, shipment-index: shipment-index })
)

(define-read-only (get-carrier-shipment-count (carrier principal))
    (default-to u0 (get count (map-get? carrier-shipment-count { carrier: carrier })))
)

(define-read-only (get-product-shipments (product-id uint) (shipment-index uint))
    (map-get? product-shipments { product-id: product-id, shipment-index: shipment-index })
)

(define-read-only (get-product-shipment-count (product-id uint))
    (default-to u0 (get count (map-get? product-shipment-count { product-id: product-id })))
)

(define-read-only (get-total-shipments)
    (var-get total-shipments)
)

(define-read-only (get-current-shipment-id)
    (var-get shipment-id-nonce)
)

(define-read-only (get-current-checkpoint-id)
    (var-get checkpoint-id-nonce)
)

;; Shipment validation
(define-read-only (is-shipment-active (shipment-id uint))
    (match (map-get? shipments { shipment-id: shipment-id })
        shipment-info (and (not (is-eq (get status shipment-info) "delivered"))
                          (not (is-eq (get status shipment-info) "cancelled")))
        false
    )
)

(define-read-only (is-shipment-delayed (shipment-id uint))
    (match (map-get? shipments { shipment-id: shipment-id })
        shipment-info (and (> stacks-block-height (get estimated-delivery shipment-info))
                          (is-none (get actual-delivery shipment-info)))
        false
    )
)

(define-read-only (get-shipment-carrier (shipment-id uint))
    (match (map-get? shipments { shipment-id: shipment-id })
        shipment-info (some (get carrier shipment-info))
        none
    )
)

(define-read-only (get-contract-owner)
    contract-owner
)

;; title: shipment-tracker
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

