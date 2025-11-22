;; title: charity-factory
;; version: 1.0.0
;; summary: Factory for deploying new instances and registries for charity
;; description: This contract manages the creation and registry of charity contracts

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-found (err u301))
(define-constant err-already-exists (err u302))
(define-constant err-unauthorized (err u303))
(define-constant err-invalid-amount (err u304))
(define-constant err-charity-inactive (err u305))
(define-constant err-goal-not-met (err u306))
(define-constant err-already-withdrawn (err u307))
(define-constant err-invalid-params (err u308))

;; Charity status constants
(define-constant status-active u1)
(define-constant status-funded u2)
(define-constant status-completed u3)
(define-constant status-cancelled u4)

;; Data Variables
(define-data-var charity-nonce uint u0)
(define-data-var registry-paused bool false)
(define-data-var minimum-goal uint u1000000) ;; 1 STX minimum
(define-data-var platform-fee-bps uint u50) ;; 0.5% fee

;; Data Maps
(define-map charities
  uint
  {
    creator: principal,
    beneficiary: principal,
    name: (string-ascii 100),
    description: (string-ascii 500),
    goal-amount: uint,
    raised-amount: uint,
    status: uint,
    created-at: uint,
    deadline: uint,
    withdrawn: bool
  }
)

(define-map charity-donations
  { charity-id: uint, donor: principal }
  uint
)

(define-map donor-donation-count
  principal
  uint
)

(define-map charity-metadata
  uint
  {
    category: (string-ascii 50),
    location: (string-ascii 100),
    website: (optional (string-ascii 200)),
    verified: bool
  }
)

(define-map authorized-verifiers principal bool)

;; Admin Functions
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers verifier true))
  )
)

(define-public (pause-registry)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set registry-paused true))
  )
)

(define-public (unpause-registry)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set registry-paused false))
  )
)

;; Create Charity
(define-public (create-charity
  (beneficiary principal)
  (name (string-ascii 100))
  (description (string-ascii 500))
  (goal-amount uint)
  (duration uint)
  (category (string-ascii 50))
  (location (string-ascii 100))
)
  (let
    (
      (charity-id (var-get charity-nonce))
      (deadline (+ stacks-block-height duration))
    )
    (asserts! (not (var-get registry-paused)) err-unauthorized)
    (asserts! (>= goal-amount (var-get minimum-goal)) err-invalid-amount)
    (asserts! (> duration u0) err-invalid-params)
    
    (map-set charities charity-id
      {
        creator: tx-sender,
        beneficiary: beneficiary,
        name: name,
        description: description,
        goal-amount: goal-amount,
        raised-amount: u0,
        status: status-active,
        created-at: stacks-block-height,
        deadline: deadline,
        withdrawn: false
      }
    )
    
    (map-set charity-metadata charity-id
      {
        category: category,
        location: location,
        website: none,
        verified: false
      }
    )
    
    (var-set charity-nonce (+ charity-id u1))
    (ok charity-id)
  )
)

;; Donate to Charity
(define-public (donate (charity-id uint) (amount uint))
  (let
    (
      (charity (unwrap! (map-get? charities charity-id) err-not-found))
      (current-donation (default-to u0 (map-get? charity-donations { charity-id: charity-id, donor: tx-sender })))
      (new-raised (+ (get raised-amount charity) amount))
      (is-goal-met (>= new-raised (get goal-amount charity)))
    )
    (asserts! (is-eq (get status charity) status-active) err-charity-inactive)
    (asserts! (<= stacks-block-height (get deadline charity)) err-invalid-params)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update donation record
    (map-set charity-donations
      { charity-id: charity-id, donor: tx-sender }
      (+ current-donation amount)
    )
    
    ;; Update donor count
    (map-set donor-donation-count
      tx-sender
      (+ (default-to u0 (map-get? donor-donation-count tx-sender)) u1)
    )
    
    ;; Update charity
    (map-set charities charity-id
      (merge charity {
        raised-amount: new-raised,
        status: (if is-goal-met status-funded status-active)
      })
    )
    
    (ok amount)
  )
)

;; Withdraw Funds
(define-public (withdraw-funds (charity-id uint))
  (let
    (
      (charity (unwrap! (map-get? charities charity-id) err-not-found))
      (raised (get raised-amount charity))
      (fee (/ (* raised (var-get platform-fee-bps)) u10000))
      (net-amount (- raised fee))
    )
    (asserts! (is-eq tx-sender (get beneficiary charity)) err-unauthorized)
    (asserts! (is-eq (get status charity) status-funded) err-goal-not-met)
    (asserts! (not (get withdrawn charity)) err-already-withdrawn)
    
    (try! (as-contract (stx-transfer? net-amount tx-sender (get beneficiary charity))))
    (try! (as-contract (stx-transfer? fee tx-sender contract-owner)))
    
    (ok (map-set charities charity-id
      (merge charity { withdrawn: true, status: status-completed })
    ))
  )
)

;; Refund (if goal not met by deadline)
(define-public (request-refund (charity-id uint))
  (let
    (
      (charity (unwrap! (map-get? charities charity-id) err-not-found))
      (donation (unwrap! (map-get? charity-donations { charity-id: charity-id, donor: tx-sender }) err-not-found))
    )
    (asserts! (> stacks-block-height (get deadline charity)) err-invalid-params)
    (asserts! (is-eq (get status charity) status-active) err-charity-inactive)
    (asserts! (> donation u0) err-invalid-amount)
    
    (try! (as-contract (stx-transfer? donation tx-sender tx-sender)))
    
    (map-delete charity-donations { charity-id: charity-id, donor: tx-sender })
    (ok donation)
  )
)

;; Verify Charity
(define-public (verify-charity (charity-id uint))
  (let
    (
      (metadata (unwrap! (map-get? charity-metadata charity-id) err-not-found))
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) err-unauthorized)
    
    (ok (map-set charity-metadata charity-id
      (merge metadata { verified: true })
    ))
  )
)

;; Update Website
(define-public (update-website (charity-id uint) (website (string-ascii 200)))
  (let
    (
      (charity (unwrap! (map-get? charities charity-id) err-not-found))
      (metadata (unwrap! (map-get? charity-metadata charity-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator charity)) err-unauthorized)
    
    (ok (map-set charity-metadata charity-id
      (merge metadata { website: (some website) })
    ))
  )
)

;; Cancel Charity
(define-public (cancel-charity (charity-id uint))
  (let
    (
      (charity (unwrap! (map-get? charities charity-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator charity)) err-unauthorized)
    (asserts! (is-eq (get status charity) status-active) err-charity-inactive)
    
    (ok (map-set charities charity-id
      (merge charity { status: status-cancelled })
    ))
  )
)

;; Read-Only Functions
(define-read-only (get-charity (charity-id uint))
  (map-get? charities charity-id)
)

(define-read-only (get-charity-metadata (charity-id uint))
  (map-get? charity-metadata charity-id)
)

(define-read-only (get-donation-amount (charity-id uint) (donor principal))
  (default-to u0 (map-get? charity-donations { charity-id: charity-id, donor: donor }))
)

(define-read-only (get-donor-total-donations (donor principal))
  (default-to u0 (map-get? donor-donation-count donor))
)

(define-read-only (get-charity-progress (charity-id uint))
  (match (map-get? charities charity-id)
    charity
      (ok {
        raised: (get raised-amount charity),
        goal: (get goal-amount charity),
        percentage: (/ (* (get raised-amount charity) u100) (get goal-amount charity))
      })
    err-not-found
  )
)

(define-read-only (is-charity-expired (charity-id uint))
  (match (map-get? charities charity-id)
    charity (ok (> stacks-block-height (get deadline charity)))
    err-not-found
  )
)

(define-read-only (get-current-nonce)
  (ok (var-get charity-nonce))
)

(define-read-only (get-platform-fee)
  (ok (var-get platform-fee-bps))
)

(define-read-only (is-verifier (address principal))
  (default-to false (map-get? authorized-verifiers address))
)

;; Administrative Functions
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-amount)
    (ok (var-set platform-fee-bps new-fee))
  )
)

(define-public (set-minimum-goal (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set minimum-goal new-minimum))
  )
)

