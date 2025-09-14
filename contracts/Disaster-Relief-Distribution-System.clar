(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_FUNDS (err u101))
(define-constant ERR_INVALID_DISASTER (err u102))
(define-constant ERR_DISASTER_NOT_ACTIVE (err u103))
(define-constant ERR_ALREADY_CLAIMED (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_DISASTER_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_SEVERITY (err u107))

(define-data-var contract-balance uint u0)
(define-data-var next-disaster-id uint u1)
(define-data-var emergency-threshold uint u3)

(define-map disasters
  { disaster-id: uint }
  {
    disaster-type: (string-ascii 50),
    severity-level: uint,
    affected-region: (string-ascii 100),
    is-active: bool,
    created-at: uint,
    total-allocated: uint,
    total-distributed: uint,
    max-claim-per-person: uint
  }
)

(define-map disaster-validators
  { validator: principal }
  { is-authorized: bool }
)

(define-map relief-claims
  { disaster-id: uint, claimant: principal }
  {
    amount-claimed: uint,
    claim-timestamp: uint,
    is-verified: bool
  }
)

(define-map beneficiary-registry
  { beneficiary: principal }
  {
    total-received: uint,
    claim-count: uint,
    is-verified: bool,
    registration-block: uint
  }
)

(define-map disaster-conditions
  { condition-type: (string-ascii 30) }
  {
    min-severity: uint,
    auto-release: bool,
    required-validators: uint
  }
)

(define-public (initialize-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set disaster-conditions 
      { condition-type: "flood" }
      { min-severity: u3, auto-release: true, required-validators: u2 }
    )
    (map-set disaster-conditions 
      { condition-type: "earthquake" }
      { min-severity: u4, auto-release: true, required-validators: u3 }
    )
    (map-set disaster-conditions 
      { condition-type: "hurricane" }
      { min-severity: u3, auto-release: true, required-validators: u2 }
    )
    (map-set disaster-conditions 
      { condition-type: "wildfire" }
      { min-severity: u2, auto-release: false, required-validators: u2 }
    )
    (ok true)
  )
)

(define-public (add-funds (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok amount)
  )
)

(define-public (authorize-validator (validator principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set disaster-validators 
      { validator: validator }
      { is-authorized: true }
    )
    (ok true)
  )
)

(define-public (register-beneficiary)
  (begin
    (map-set beneficiary-registry
      { beneficiary: tx-sender }
      {
        total-received: u0,
        claim-count: u0,
        is-verified: true,
        registration-block: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (declare-disaster 
  (disaster-type (string-ascii 50))
  (severity-level uint)
  (affected-region (string-ascii 100))
  (total-allocation uint)
  (max-claim uint))
  (let
    (
      (disaster-id (var-get next-disaster-id))
      (validator-authorized (default-to false (get is-authorized (map-get? disaster-validators { validator: tx-sender }))))
    )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) validator-authorized) ERR_UNAUTHORIZED)
    (asserts! (and (> severity-level u0) (<= severity-level u5)) ERR_INVALID_SEVERITY)
    (asserts! (> total-allocation u0) ERR_INVALID_AMOUNT)
    (asserts! (<= total-allocation (var-get contract-balance)) ERR_INSUFFICIENT_FUNDS)
    
    (map-set disasters
      { disaster-id: disaster-id }
      {
        disaster-type: disaster-type,
        severity-level: severity-level,
        affected-region: affected-region,
        is-active: true,
        created-at: stacks-block-height,
        total-allocated: total-allocation,
        total-distributed: u0,
        max-claim-per-person: max-claim
      }
    )
    (var-set next-disaster-id (+ disaster-id u1))
    (ok disaster-id)
  )
)

(define-public (claim-relief (disaster-id uint) (requested-amount uint))
  (let
    (
      (disaster-info (unwrap! (map-get? disasters { disaster-id: disaster-id }) ERR_INVALID_DISASTER))
      (beneficiary-info (unwrap! (map-get? beneficiary-registry { beneficiary: tx-sender }) ERR_UNAUTHORIZED))
      (existing-claim (map-get? relief-claims { disaster-id: disaster-id, claimant: tx-sender }))
    )
    (asserts! (get is-active disaster-info) ERR_DISASTER_NOT_ACTIVE)
    (asserts! (is-none existing-claim) ERR_ALREADY_CLAIMED)
    (asserts! (get is-verified beneficiary-info) ERR_UNAUTHORIZED)
    (asserts! (> requested-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= requested-amount (get max-claim-per-person disaster-info)) ERR_INVALID_AMOUNT)
    (asserts! (<= (+ (get total-distributed disaster-info) requested-amount) (get total-allocated disaster-info)) ERR_INSUFFICIENT_FUNDS)
    
    (try! (as-contract (stx-transfer? requested-amount tx-sender tx-sender)))
    
    (map-set relief-claims
      { disaster-id: disaster-id, claimant: tx-sender }
      {
        amount-claimed: requested-amount,
        claim-timestamp: stacks-block-height,
        is-verified: true
      }
    )
    
    (map-set disasters
      { disaster-id: disaster-id }
      (merge disaster-info { total-distributed: (+ (get total-distributed disaster-info) requested-amount) })
    )
    
    (map-set beneficiary-registry
      { beneficiary: tx-sender }
      (merge beneficiary-info 
        { 
          total-received: (+ (get total-received beneficiary-info) requested-amount),
          claim-count: (+ (get claim-count beneficiary-info) u1)
        }
      )
    )
    
    (var-set contract-balance (- (var-get contract-balance) requested-amount))
    (ok requested-amount)
  )
)

(define-public (deactivate-disaster (disaster-id uint))
  (let
    (
      (disaster-info (unwrap! (map-get? disasters { disaster-id: disaster-id }) ERR_INVALID_DISASTER))
      (validator-authorized (default-to false (get is-authorized (map-get? disaster-validators { validator: tx-sender }))))
    )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) validator-authorized) ERR_UNAUTHORIZED)
    (asserts! (get is-active disaster-info) ERR_DISASTER_NOT_ACTIVE)
    
    (map-set disasters
      { disaster-id: disaster-id }
      (merge disaster-info { is-active: false })
    )
    (ok true)
  )
)

(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= amount (var-get contract-balance)) ERR_INSUFFICIENT_FUNDS)
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    (ok amount)
  )
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (get-disaster-info (disaster-id uint))
  (map-get? disasters { disaster-id: disaster-id })
)

(define-read-only (get-beneficiary-info (beneficiary principal))
  (map-get? beneficiary-registry { beneficiary: beneficiary })
)

(define-read-only (get-claim-info (disaster-id uint) (claimant principal))
  (map-get? relief-claims { disaster-id: disaster-id, claimant: claimant })
)

(define-read-only (is-validator-authorized (validator principal))
  (default-to false (get is-authorized (map-get? disaster-validators { validator: validator })))
)

(define-read-only (get-disaster-condition (condition-type (string-ascii 30)))
  (map-get? disaster-conditions { condition-type: condition-type })
)

(define-read-only (check-auto-release-conditions (disaster-type (string-ascii 30)) (severity uint))
  (let
    (
      (condition (map-get? disaster-conditions { condition-type: disaster-type }))
    )
    (match condition
      some-condition (and 
        (get auto-release some-condition)
        (>= severity (get min-severity some-condition))
      )
      false
    )
  )
)
