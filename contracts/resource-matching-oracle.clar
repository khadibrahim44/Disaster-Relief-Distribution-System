(define-constant ERR_UNAUTHORIZED (err u600))
(define-constant ERR_INVALID_MATCH (err u601))
(define-constant ERR_MATCH_CLOSED (err u602))
(define-constant ERR_INSUFFICIENT_STAKE (err u603))
(define-constant ERR_ALREADY_FINALIZED (err u604))
(define-constant ERR_NO_BIDS (err u605))

(define-data-var next-match-id uint u1)
(define-data-var min-stake-amount uint u10000)
(define-data-var bidding-window-blocks uint u144)

(define-map resource-matches
  { match-id: uint }
  {
    source-disaster-id: uint,
    supply-type: (string-ascii 50),
    available-quantity: uint,
    source-location: (string-ascii 100),
    coordinator: principal,
    stake-amount: uint,
    created-at: uint,
    expires-at: uint,
    is-finalized: bool,
    winning-bid: (optional uint)
  }
)

(define-map match-bids
  { match-id: uint, bidder: principal }
  {
    target-disaster-id: uint,
    bid-stake: uint,
    justification-hash: (buff 32),
    priority-score: uint,
    bid-timestamp: uint
  }
)

(define-map coordinator-reputation
  { coordinator: principal }
  {
    successful-matches: uint,
    slashed-stakes: uint,
    total-volume: uint,
    reputation-score: uint
  }
)

(define-public (create-resource-match
  (source-disaster-id uint)
  (supply-type (string-ascii 50))
  (quantity uint)
  (source-location (string-ascii 100))
  (stake-amount uint))
  (let
    (
      (match-id (var-get next-match-id))
      (expiry-block (+ stacks-block-height (var-get bidding-window-blocks)))
    )
    (asserts! (>= stake-amount (var-get min-stake-amount)) ERR_INSUFFICIENT_STAKE)
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    (map-set resource-matches
      { match-id: match-id }
      {
        source-disaster-id: source-disaster-id,
        supply-type: supply-type,
        available-quantity: quantity,
        source-location: source-location,
        coordinator: tx-sender,
        stake-amount: stake-amount,
        created-at: stacks-block-height,
        expires-at: expiry-block,
        is-finalized: false,
        winning-bid: none
      }
    )
    (var-set next-match-id (+ match-id u1))
    (ok match-id)
  )
)

(define-public (bid-for-resource
  (match-id uint)
  (target-disaster-id uint)
  (bid-stake uint)
  (justification-hash (buff 32))
  (priority-score uint))
  (let
    (
      (match-data (unwrap! (map-get? resource-matches { match-id: match-id }) ERR_INVALID_MATCH))
    )
    (asserts! (< stacks-block-height (get expires-at match-data)) ERR_MATCH_CLOSED)
    (asserts! (not (get is-finalized match-data)) ERR_ALREADY_FINALIZED)
    (asserts! (>= bid-stake (var-get min-stake-amount)) ERR_INSUFFICIENT_STAKE)
    (try! (stx-transfer? bid-stake tx-sender (as-contract tx-sender)))
    (map-set match-bids
      { match-id: match-id, bidder: tx-sender }
      {
        target-disaster-id: target-disaster-id,
        bid-stake: bid-stake,
        justification-hash: justification-hash,
        priority-score: priority-score,
        bid-timestamp: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (finalize-match (match-id uint) (winning-bidder principal))
  (let
    (
      (match-data (unwrap! (map-get? resource-matches { match-id: match-id }) ERR_INVALID_MATCH))
      (winning-bid (unwrap! (map-get? match-bids { match-id: match-id, bidder: winning-bidder }) ERR_NO_BIDS))
    )
    (asserts! (is-eq tx-sender (get coordinator match-data)) ERR_UNAUTHORIZED)
    (asserts! (>= stacks-block-height (get expires-at match-data)) ERR_MATCH_CLOSED)
    (asserts! (not (get is-finalized match-data)) ERR_ALREADY_FINALIZED)
    (try! (as-contract (stx-transfer? (get bid-stake winning-bid) tx-sender winning-bidder)))
    (try! (as-contract (stx-transfer? (get stake-amount match-data) tx-sender (get coordinator match-data))))
    (map-set resource-matches
      { match-id: match-id }
      (merge match-data { is-finalized: true, winning-bid: (some (get bid-stake winning-bid)) })
    )
    (unwrap-panic (update-coordinator-rep (get coordinator match-data) true (get available-quantity match-data)))
    (unwrap-panic (update-coordinator-rep winning-bidder true (get available-quantity match-data)))
    (ok winning-bidder)
  )
)

(define-private (update-coordinator-rep (coordinator principal) (is-successful bool) (volume uint))
  (let
    (
      (current-rep (default-to 
        { successful-matches: u0, slashed-stakes: u0, total-volume: u0, reputation-score: u50 }
        (map-get? coordinator-reputation { coordinator: coordinator })
      ))
    )
    (map-set coordinator-reputation
      { coordinator: coordinator }
      (merge current-rep {
        successful-matches: (if is-successful (+ (get successful-matches current-rep) u1) (get successful-matches current-rep)),
        total-volume: (+ (get total-volume current-rep) volume),
        reputation-score: (if is-successful (+ (get reputation-score current-rep) u5) (get reputation-score current-rep))
      })
    )
    (ok true)
  )
)

(define-read-only (get-match-info (match-id uint))
  (map-get? resource-matches { match-id: match-id })
)

(define-read-only (get-bid-info (match-id uint) (bidder principal))
  (map-get? match-bids { match-id: match-id, bidder: bidder })
)

(define-read-only (get-coordinator-stats (coordinator principal))
  (map-get? coordinator-reputation { coordinator: coordinator })
)
