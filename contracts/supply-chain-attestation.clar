(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_INVALID_SUPPLY_ID (err u401))
(define-constant ERR_INVALID_CHECKPOINT (err u402))
(define-constant ERR_SUPPLY_DELIVERED (err u403))
(define-constant ERR_INSUFFICIENT_QUANTITY (err u404))

(define-data-var next-supply-id uint u1)

(define-map supply-shipments
  { supply-id: uint }
  {
    disaster-id: uint,
    supplier: principal,
    supply-type: (string-ascii 50),
    total-quantity: uint,
    remaining-quantity: uint,
    origin-location: (string-ascii 100),
    target-location: (string-ascii 100),
    current-custodian: principal,
    is-delivered: bool,
    created-at: uint
  }
)

(define-map custody-attestations
  { supply-id: uint, checkpoint-id: uint }
  {
    custodian: principal,
    location: (string-ascii 100),
    quantity-received: uint,
    attestation-hash: (buff 32),
    timestamp: uint,
    verified-by: (optional principal)
  }
)

(define-map custodian-registry
  { custodian: principal }
  {
    organization-name: (string-ascii 100),
    is-authorized: bool,
    total-handled: uint,
    reputation-score: uint
  }
)

(define-public (register-custodian (org-name (string-ascii 100)))
  (begin
    (map-set custodian-registry
      { custodian: tx-sender }
      {
        organization-name: org-name,
        is-authorized: true,
        total-handled: u0,
        reputation-score: u100
      }
    )
    (ok true)
  )
)

(define-public (create-supply-shipment
  (disaster-id uint)
  (supply-type (string-ascii 50))
  (quantity uint)
  (origin (string-ascii 100))
  (target (string-ascii 100)))
  (let
    ((supply-id (var-get next-supply-id)))
    (map-set supply-shipments
      { supply-id: supply-id }
      {
        disaster-id: disaster-id,
        supplier: tx-sender,
        supply-type: supply-type,
        total-quantity: quantity,
        remaining-quantity: quantity,
        origin-location: origin,
        target-location: target,
        current-custodian: tx-sender,
        is-delivered: false,
        created-at: stacks-block-height
      }
    )
    (var-set next-supply-id (+ supply-id u1))
    (ok supply-id)
  )
)

(define-public (create-custody-attestation
  (supply-id uint)
  (checkpoint-id uint)
  (location (string-ascii 100))
  (quantity-received uint)
  (proof-hash (buff 32)))
  (let
    (
      (supply-info (unwrap! (map-get? supply-shipments { supply-id: supply-id }) ERR_INVALID_SUPPLY_ID))
      (custodian-info (unwrap! (map-get? custodian-registry { custodian: tx-sender }) ERR_UNAUTHORIZED))
    )
    (asserts! (get is-authorized custodian-info) ERR_UNAUTHORIZED)
    (asserts! (not (get is-delivered supply-info)) ERR_SUPPLY_DELIVERED)
    (asserts! (<= quantity-received (get remaining-quantity supply-info)) ERR_INSUFFICIENT_QUANTITY)
    
    (map-set custody-attestations
      { supply-id: supply-id, checkpoint-id: checkpoint-id }
      {
        custodian: tx-sender,
        location: location,
        quantity-received: quantity-received,
        attestation-hash: proof-hash,
        timestamp: stacks-block-height,
        verified-by: none
      }
    )
    
    (map-set supply-shipments
      { supply-id: supply-id }
      (merge supply-info {
        current-custodian: tx-sender,
        remaining-quantity: (- (get remaining-quantity supply-info) quantity-received),
        is-delivered: (is-eq (- (get remaining-quantity supply-info) quantity-received) u0)
      })
    )
    
    (map-set custodian-registry
      { custodian: tx-sender }
      (merge custodian-info {
        total-handled: (+ (get total-handled custodian-info) quantity-received),
        reputation-score: (if (> (get reputation-score custodian-info) u195) u200 (+ (get reputation-score custodian-info) u5))
      })
    )
    
    (ok checkpoint-id)
  )
)

(define-read-only (get-supply-info (supply-id uint))
  (map-get? supply-shipments { supply-id: supply-id })
)

(define-read-only (get-custody-attestation (supply-id uint) (checkpoint-id uint))
  (map-get? custody-attestations { supply-id: supply-id, checkpoint-id: checkpoint-id })
)

(define-read-only (get-custodian-info (custodian principal))
  (map-get? custodian-registry { custodian: custodian })
)
