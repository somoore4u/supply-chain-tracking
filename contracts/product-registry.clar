;; Product Registry Smart Contract
;; A comprehensive smart contract to register and authenticate products in the supply chain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-product-inactive (err u105))

;; Data Variables
(define-data-var product-id-nonce uint u0)
(define-data-var total-products uint u0)

;; Data Maps
(define-map products
    { product-id: uint }
    {
        name: (string-ascii 50),
        description: (string-ascii 200),
        manufacturer: principal,
        created-at: uint,
        category: (string-ascii 30),
        batch-number: (string-ascii 20),
        price: uint,
        status: (string-ascii 20),
        current-owner: principal,
        verified: bool,
        metadata-hash: (string-ascii 64)
    }
)

(define-map product-ownership-history
    { product-id: uint, transfer-id: uint }
    {
        from: principal,
        to: principal,
        timestamp: uint,
        price: uint,
        notes: (string-ascii 100)
    }
)

(define-map product-transfer-count
    { product-id: uint }
    { count: uint }
)

(define-map authorized-manufacturers
    { manufacturer: principal }
    { authorized: bool, registered-at: uint }
)

(define-map manufacturer-products
    { manufacturer: principal, product-index: uint }
    { product-id: uint }
)

(define-map manufacturer-product-count
    { manufacturer: principal }
    { count: uint }
)

;; Authorization Functions
(define-public (authorize-manufacturer (manufacturer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-manufacturers
            { manufacturer: manufacturer }
            { authorized: true, registered-at: stacks-block-height }
        )
        (ok true)
    )
)

(define-public (revoke-manufacturer (manufacturer principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (map-set authorized-manufacturers
            { manufacturer: manufacturer }
            { authorized: false, registered-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Product Registration
(define-public (register-product
    (name (string-ascii 50))
    (description (string-ascii 200))
    (category (string-ascii 30))
    (batch-number (string-ascii 20))
    (price uint)
    (metadata-hash (string-ascii 64))
)
    (let
        (
            (new-product-id (+ (var-get product-id-nonce) u1))
            (manufacturer tx-sender)
            (manufacturer-count (default-to u0 (get count (map-get? manufacturer-product-count { manufacturer: manufacturer }))))
        )
        (asserts! (> (len name) u0) err-invalid-input)
        (asserts! (> (len description) u0) err-invalid-input)
        (asserts! (> price u0) err-invalid-input)
        (asserts! (is-authorized-manufacturer manufacturer) err-unauthorized)
        
        ;; Register the product
        (map-set products
            { product-id: new-product-id }
            {
                name: name,
                description: description,
                manufacturer: manufacturer,
                created-at: stacks-block-height,
                category: category,
                batch-number: batch-number,
                price: price,
                status: "active",
                current-owner: manufacturer,
                verified: true,
                metadata-hash: metadata-hash
            }
        )
        
        ;; Update manufacturer product tracking
        (map-set manufacturer-products
            { manufacturer: manufacturer, product-index: manufacturer-count }
            { product-id: new-product-id }
        )
        
        (map-set manufacturer-product-count
            { manufacturer: manufacturer }
            { count: (+ manufacturer-count u1) }
        )
        
        ;; Initialize transfer count
        (map-set product-transfer-count
            { product-id: new-product-id }
            { count: u0 }
        )
        
        ;; Update global counters
        (var-set product-id-nonce new-product-id)
        (var-set total-products (+ (var-get total-products) u1))
        
        (ok new-product-id)
    )
)

;; Ownership Transfer
(define-public (transfer-ownership
    (product-id uint)
    (new-owner principal)
    (transfer-price uint)
    (notes (string-ascii 100))
)
    (let
        (
            (product-info (unwrap! (map-get? products { product-id: product-id }) err-not-found))
            (transfer-count (default-to u0 (get count (map-get? product-transfer-count { product-id: product-id }))))
        )
        (asserts! (is-eq tx-sender (get current-owner product-info)) err-unauthorized)
        (asserts! (is-eq (get status product-info) "active") err-product-inactive)
        (asserts! (not (is-eq tx-sender new-owner)) err-invalid-input)
        
        ;; Record the transfer in history
        (map-set product-ownership-history
            { product-id: product-id, transfer-id: transfer-count }
            {
                from: tx-sender,
                to: new-owner,
                timestamp: stacks-block-height,
                price: transfer-price,
                notes: notes
            }
        )
        
        ;; Update product owner
        (map-set products
            { product-id: product-id }
            (merge product-info { current-owner: new-owner })
        )
        
        ;; Update transfer count
        (map-set product-transfer-count
            { product-id: product-id }
            { count: (+ transfer-count u1) }
        )
        
        (ok true)
    )
)

;; Status Management
(define-public (update-product-status
    (product-id uint)
    (new-status (string-ascii 20))
)
    (let
        (
            (product-info (unwrap! (map-get? products { product-id: product-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get current-owner product-info)) err-unauthorized)
        
        (map-set products
            { product-id: product-id }
            (merge product-info { status: new-status })
        )
        
        (ok true)
    )
)

;; Verification Management
(define-public (verify-product (product-id uint))
    (let
        (
            (product-info (unwrap! (map-get? products { product-id: product-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set products
            { product-id: product-id }
            (merge product-info { verified: true })
        )
        
        (ok true)
    )
)

(define-public (revoke-verification (product-id uint))
    (let
        (
            (product-info (unwrap! (map-get? products { product-id: product-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set products
            { product-id: product-id }
            (merge product-info { verified: false })
        )
        
        (ok true)
    )
)

;; Read-only Functions
(define-read-only (get-product-info (product-id uint))
    (map-get? products { product-id: product-id })
)

(define-read-only (get-ownership-history (product-id uint) (transfer-id uint))
    (map-get? product-ownership-history { product-id: product-id, transfer-id: transfer-id })
)

(define-read-only (get-transfer-count (product-id uint))
    (default-to u0 (get count (map-get? product-transfer-count { product-id: product-id })))
)

(define-read-only (is-authorized-manufacturer (manufacturer principal))
    (default-to false (get authorized (map-get? authorized-manufacturers { manufacturer: manufacturer })))
)

(define-read-only (get-manufacturer-info (manufacturer principal))
    (map-get? authorized-manufacturers { manufacturer: manufacturer })
)

(define-read-only (get-manufacturer-products (manufacturer principal) (product-index uint))
    (map-get? manufacturer-products { manufacturer: manufacturer, product-index: product-index })
)

(define-read-only (get-manufacturer-product-count (manufacturer principal))
    (default-to u0 (get count (map-get? manufacturer-product-count { manufacturer: manufacturer })))
)

(define-read-only (get-total-products)
    (var-get total-products)
)

(define-read-only (get-current-product-id)
    (var-get product-id-nonce)
)

(define-read-only (get-contract-owner)
    contract-owner
)

;; Product validation
(define-read-only (is-product-active (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-info (is-eq (get status product-info) "active")
        false
    )
)

(define-read-only (is-product-verified (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-info (get verified product-info)
        false
    )
)

(define-read-only (get-product-owner (product-id uint))
    (match (map-get? products { product-id: product-id })
        product-info (some (get current-owner product-info))
        none
    )
)

;; title: product-registry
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

