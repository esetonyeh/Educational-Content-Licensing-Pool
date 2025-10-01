;; Educational Content Licensing Pool Smart Contract
;; A decentralized platform for licensing educational content with revenue sharing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-expired (err u106))
(define-constant err-not-expired (err u107))
(define-constant err-invalid-percentage (err u108))
(define-constant err-license-inactive (err u109))
(define-constant err-already-licensed (err u110))

;; Platform fee (5%)
(define-constant platform-fee-percentage u5)

;; Data Variables
(define-data-var content-nonce uint u0)
(define-data-var license-nonce uint u0)
(define-data-var total-revenue uint u0)

;; Data Maps

;; Content Registry
(define-map contents
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    content-hash: (string-ascii 64),
    price-per-license: uint,
    license-duration: uint, ;; in seconds
    revenue-share-percentage: uint, ;; percentage for creator (0-100)
    total-licenses-sold: uint,
    total-revenue: uint,
    active: bool,
    created-at: uint
  }
)

;; License Records
(define-map licenses
  uint
  {
    content-id: uint,
    licensee: principal,
    purchase-time: uint,
    expiry-time: uint,
    amount-paid: uint,
    active: bool
  }
)

;; User Licenses (for quick lookup)
(define-map user-content-licenses
  { user: principal, content-id: uint }
  uint ;; license-id
)

;; Creator Earnings
(define-map creator-balances
  principal
  uint
)

;; Platform Earnings
(define-data-var platform-balance uint u0)

;; Read-only functions

(define-read-only (get-content (content-id uint))
  (map-get? contents content-id)
)

(define-read-only (get-license (license-id uint))
  (map-get? licenses license-id)
)

(define-read-only (get-user-license (user principal) (content-id uint))
  (match (map-get? user-content-licenses { user: user, content-id: content-id })
    license-id (map-get? licenses license-id)
    none
  )
)

(define-read-only (is-license-valid (license-id uint) (current-time uint))
  (match (map-get? licenses license-id)
    license (and 
              (get active license)
              (>= (get expiry-time license) current-time)
            )
    false
  )
)

(define-read-only (get-creator-balance (creator principal))
  (default-to u0 (map-get? creator-balances creator))
)

(define-read-only (get-platform-balance)
  (var-get platform-balance)
)

(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

(define-read-only (get-content-nonce)
  (var-get content-nonce)
)

(define-read-only (get-license-nonce)
  (var-get license-nonce)
)

;; Private functions

(define-private (distribute-payment (amount uint) (creator principal) (revenue-share uint))
  (begin
    (let
      (
        (platform-fee (/ (* amount platform-fee-percentage) u100))
        (creator-share (/ (* amount revenue-share) u100))
        (remaining (- amount (+ platform-fee creator-share)))
      )
      ;; Update platform balance
      (var-set platform-balance (+ (var-get platform-balance) platform-fee))
      
      ;; Update creator balance
      (map-set creator-balances 
        creator 
        (+ (get-creator-balance creator) (+ creator-share remaining))
      )
      
      ;; Update total revenue
      (var-set total-revenue (+ (var-get total-revenue) amount))
    )
    true
  )
)

;; Public functions

;; Register new educational content
(define-public (register-content 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (content-hash (string-ascii 64))
  (price-per-license uint)
  (license-duration uint)
  (revenue-share-percentage uint)
  (created-at uint)
)
  (let
    (
      (content-id (+ (var-get content-nonce) u1))
    )
    ;; Validate inputs
    (asserts! (> price-per-license u0) err-invalid-amount)
    (asserts! (> license-duration u0) err-invalid-amount)
    (asserts! (<= revenue-share-percentage u100) err-invalid-percentage)
    
    ;; Create content entry
    (map-set contents content-id {
      creator: tx-sender,
      title: title,
      description: description,
      content-hash: content-hash,
      price-per-license: price-per-license,
      license-duration: license-duration,
      revenue-share-percentage: revenue-share-percentage,
      total-licenses-sold: u0,
      total-revenue: u0,
      active: true,
      created-at: created-at
    })
    
    ;; Increment nonce
    (var-set content-nonce content-id)
    (ok content-id)
  )
)

;; Purchase a license for content
(define-public (purchase-license (content-id uint) (current-time uint))
  (let
    (
      (content (unwrap! (map-get? contents content-id) err-not-found))
      (price (get price-per-license content))
      (creator (get creator content))
      (duration (get license-duration content))
      (revenue-share (get revenue-share-percentage content))
      (license-id (+ (var-get license-nonce) u1))
      (expiry-time (+ current-time duration))
    )
    ;; Validate content is active
    (asserts! (get active content) err-license-inactive)
    
    ;; Check if user already has an active license
    (asserts! (is-none (map-get? user-content-licenses { user: tx-sender, content-id: content-id }))
              err-already-licensed)
    
    ;; Transfer payment from buyer to contract
    (try! (stx-transfer? price tx-sender (as-contract tx-sender)))
    
    ;; Create license
    (map-set licenses license-id {
      content-id: content-id,
      licensee: tx-sender,
      purchase-time: current-time,
      expiry-time: expiry-time,
      amount-paid: price,
      active: true
    })
    
    ;; Map user to license
    (map-set user-content-licenses 
      { user: tx-sender, content-id: content-id }
      license-id
    )
    
    ;; Update content statistics
    (map-set contents content-id
      (merge content {
        total-licenses-sold: (+ (get total-licenses-sold content) u1),
        total-revenue: (+ (get total-revenue content) price)
      })
    )
    
    ;; Distribute payment
    (distribute-payment price creator revenue-share)
    
    ;; Increment license nonce
    (var-set license-nonce license-id)
    (ok license-id)
  )
)

;; Update content information (creator only)
(define-public (update-content 
  (content-id uint)
  (price-per-license uint)
  (license-duration uint)
  (active bool)
)
  (let
    (
      (content (unwrap! (map-get? contents content-id) err-not-found))
    )
    ;; Verify caller is creator
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    ;; Validate inputs
    (asserts! (> price-per-license u0) err-invalid-amount)
    (asserts! (> license-duration u0) err-invalid-amount)
    
    ;; Update content
    (map-set contents content-id
      (merge content {
        price-per-license: price-per-license,
        license-duration: license-duration,
        active: active
      })
    )
    (ok true)
  )
)

;; Deactivate content (creator only)
(define-public (deactivate-content (content-id uint))
  (let
    (
      (content (unwrap! (map-get? contents content-id) err-not-found))
    )
    ;; Verify caller is creator
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    ;; Deactivate
    (map-set contents content-id
      (merge content { active: false })
    )
    (ok true)
  )
)

;; Withdraw creator earnings
(define-public (withdraw-creator-earnings)
  (let
    (
      (balance (get-creator-balance tx-sender))
    )
    ;; Check balance
    (asserts! (> balance u0) err-insufficient-balance)
    
    ;; Reset balance
    (map-set creator-balances tx-sender u0)
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? balance tx-sender tx-sender)))
    (ok balance)
  )
)

;; Withdraw platform earnings (owner only)
(define-public (withdraw-platform-earnings)
  (let
    (
      (balance (var-get platform-balance))
    )
    ;; Verify owner
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Check balance
    (asserts! (> balance u0) err-insufficient-balance)
    
    ;; Reset balance
    (var-set platform-balance u0)
    
    ;; Transfer funds
    (try! (as-contract (stx-transfer? balance contract-owner contract-owner)))
    (ok balance)
  )
)

;; Revoke license (for expired or refund scenarios)
(define-public (revoke-license (license-id uint))
  (let
    (
      (license (unwrap! (map-get? licenses license-id) err-not-found))
      (content (unwrap! (map-get? contents (get content-id license)) err-not-found))
    )
    ;; Only creator or contract owner can revoke
    (asserts! (or 
                (is-eq tx-sender (get creator content))
                (is-eq tx-sender contract-owner)
              )
              err-unauthorized)
    
    ;; Deactivate license
    (map-set licenses license-id
      (merge license { active: false })
    )
    
    ;; Remove user mapping
    (map-delete user-content-licenses 
      { user: (get licensee license), content-id: (get content-id license) }
    )
    
    (ok true)
  )
)