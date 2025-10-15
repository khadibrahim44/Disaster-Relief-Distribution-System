(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_INVALID_SUPPLY (err u501))
(define-constant ERR_EXPIRED (err u502))
(define-constant ERR_NOT_EXPIRING (err u503))
(define-constant ERR_ALREADY_FLAGGED (err u504))

(define-data-var expiration-threshold-blocks uint u1440)
(define-data-var critical-threshold-blocks uint u288)
(define-data-var contract-owner principal tx-sender)

(define-map perishable-supplies
  { supply-id: uint }
  {
    expiration-block: uint,
    current-location: (string-ascii 100),
    is-flagged-critical: bool,
    flagged-at: (optional uint),
    reallocation-count: uint
  }
)

(define-map reallocation-proposals
  { supply-id: uint, proposal-id: uint }
  {
    proposer: principal,
    target-location: (string-ascii 100),
    justification: (string-ascii 200),
    blocks-until-expiry: uint,
    proposed-at: uint,
    is-executed: bool
  }
)

(define-map supply-reallocation-history
  { supply-id: uint }
  {
    total-reallocations: uint,
    last-reallocation-block: uint,
    expired-flag: bool
  }
)

(define-public (register-perishable-supply
  (supply-id uint)
  (expiration-block uint)
  (current-location (string-ascii 100)))
  (begin
    (asserts! (> expiration-block stacks-block-height) ERR_EXPIRED)
    (map-set perishable-supplies
      { supply-id: supply-id }
      {
        expiration-block: expiration-block,
        current-location: current-location,
        is-flagged-critical: false,
        flagged-at: none,
        reallocation-count: u0
      }
    )
    (map-set supply-reallocation-history
      { supply-id: supply-id }
      {
        total-reallocations: u0,
        last-reallocation-block: u0,
        expired-flag: false
      }
    )
    (ok supply-id)
  )
)

(define-public (flag-critical-expiration (supply-id uint))
  (let
    (
      (supply-data (unwrap! (map-get? perishable-supplies { supply-id: supply-id }) ERR_INVALID_SUPPLY))
      (blocks-remaining (- (get expiration-block supply-data) stacks-block-height))
    )
    (asserts! (not (get is-flagged-critical supply-data)) ERR_ALREADY_FLAGGED)
    (asserts! (<= blocks-remaining (var-get critical-threshold-blocks)) ERR_NOT_EXPIRING)
    (map-set perishable-supplies
      { supply-id: supply-id }
      (merge supply-data {
        is-flagged-critical: true,
        flagged-at: (some stacks-block-height)
      })
    )
    (ok blocks-remaining)
  )
)

(define-public (propose-reallocation
  (supply-id uint)
  (target-location (string-ascii 100))
  (justification (string-ascii 200)))
  (let
    (
      (supply-data (unwrap! (map-get? perishable-supplies { supply-id: supply-id }) ERR_INVALID_SUPPLY))
      (blocks-remaining (- (get expiration-block supply-data) stacks-block-height))
      (proposal-id (get reallocation-count supply-data))
    )
    (asserts! (> blocks-remaining u0) ERR_EXPIRED)
    (map-set reallocation-proposals
      { supply-id: supply-id, proposal-id: proposal-id }
      {
        proposer: tx-sender,
        target-location: target-location,
        justification: justification,
        blocks-until-expiry: blocks-remaining,
        proposed-at: stacks-block-height,
        is-executed: false
      }
    )
    (map-set perishable-supplies
      { supply-id: supply-id }
      (merge supply-data {
        reallocation-count: (+ proposal-id u1)
      })
    )
    (ok proposal-id)
  )
)

(define-read-only (get-expiration-status (supply-id uint))
  (let
    (
      (supply-data (map-get? perishable-supplies { supply-id: supply-id }))
    )
    (match supply-data
      some-supply (let
        (
          (blocks-remaining (- (get expiration-block some-supply) stacks-block-height))
          (is-critical (<= blocks-remaining (var-get critical-threshold-blocks)))
          (is-warning (and (> blocks-remaining (var-get critical-threshold-blocks))
                          (<= blocks-remaining (var-get expiration-threshold-blocks))))
        )
        (ok {
          blocks-remaining: blocks-remaining,
          is-critical: is-critical,
          is-warning: is-warning,
          is-flagged: (get is-flagged-critical some-supply)
        })
      )
      ERR_INVALID_SUPPLY
    )
  )
)

(define-read-only (get-supply-data (supply-id uint))
  (map-get? perishable-supplies { supply-id: supply-id })
)

(define-read-only (get-reallocation-proposal (supply-id uint) (proposal-id uint))
  (map-get? reallocation-proposals { supply-id: supply-id, proposal-id: proposal-id })
)

(define-read-only (get-reallocation-history (supply-id uint))
  (map-get? supply-reallocation-history { supply-id: supply-id })
)
