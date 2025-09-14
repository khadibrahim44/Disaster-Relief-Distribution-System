(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_INVALID_IMPACT_ID (err u201))
(define-constant ERR_DUPLICATE_REPORT (err u202))
(define-constant ERR_INVALID_SCORE (err u203))
(define-constant ERR_INSUFFICIENT_REPORTS (err u204))

(define-data-var next-impact-id uint u1)
(define-data-var min-reports-threshold uint u3)

(define-map impact-assessments
  { impact-id: uint }
  {
    disaster-id: uint,
    region: (string-ascii 100),
    population-affected: uint,
    infrastructure-damage: uint,
    economic-loss: uint,
    composite-score: uint,
    report-count: uint,
    is-verified: bool,
    created-at: uint
  }
)

(define-map validator-reports
  { impact-id: uint, validator: principal }
  {
    damage-score: uint,
    population-estimate: uint,
    infrastructure-score: uint,
    timestamp: uint,
    is-verified: bool
  }
)

(define-map region-priorities
  { region: (string-ascii 100) }
  {
    priority-level: uint,
    allocation-percentage: uint,
    last-updated: uint
  }
)

(define-public (submit-impact-report 
  (disaster-id uint)
  (region (string-ascii 100))
  (damage-score uint)
  (population-estimate uint)
  (infrastructure-score uint))
  (let
    (
      (impact-id (var-get next-impact-id))
      (existing-report (map-get? validator-reports { impact-id: impact-id, validator: tx-sender }))
    )
    (asserts! (is-none existing-report) ERR_DUPLICATE_REPORT)
    (asserts! (and (<= damage-score u100) (<= infrastructure-score u100)) ERR_INVALID_SCORE)
    
    (map-set validator-reports
      { impact-id: impact-id, validator: tx-sender }
      {
        damage-score: damage-score,
        population-estimate: population-estimate,
        infrastructure-score: infrastructure-score,
        timestamp: stacks-block-height,
        is-verified: true
      }
    )
    
    (match (map-get? impact-assessments { impact-id: impact-id })
      existing-assessment (update-impact-score impact-id existing-assessment)
      (create-new-assessment impact-id disaster-id region)
    )
  )
) 

(define-private (create-new-assessment (impact-id uint) (disaster-id uint) (region (string-ascii 100)))
  (begin
    (map-set impact-assessments
      { impact-id: impact-id }
      {
        disaster-id: disaster-id,
        region: region,
        population-affected: u0,
        infrastructure-damage: u0,
        economic-loss: u0,
        composite-score: u0,
        report-count: u1,
        is-verified: false,
        created-at: stacks-block-height
      }
    )
    (var-set next-impact-id (+ impact-id u1))
    (ok impact-id)
  )
)

(define-private (update-impact-score (impact-id uint) (assessment (tuple (disaster-id uint) (region (string-ascii 100)) (population-affected uint) (infrastructure-damage uint) (economic-loss uint) (composite-score uint) (report-count uint) (is-verified bool) (created-at uint))))
  (let
    (
      (new-count (+ (get report-count assessment) u1))
      (calculated-score (calculate-composite-score impact-id))
    )
    (map-set impact-assessments
      { impact-id: impact-id }
      (merge assessment 
        { 
          report-count: new-count,
          composite-score: calculated-score,
          is-verified: (>= new-count (var-get min-reports-threshold))
        }
      )
    )
    (begin
      (if (>= new-count (var-get min-reports-threshold))
        (unwrap-panic (update-region-priority (get region assessment) calculated-score))
        true
      )
      (ok impact-id)
    )
  ) 
)

(define-private (calculate-composite-score (impact-id uint))
  (let 
    (
      (result (fold aggregate-scores (list u1 u2 u3 u4 u5) { impact-id: impact-id, total-score: u0, count: u0 }))
    )
    (if (> (get count result) u0)
      (/ (get total-score result) (get count result))
      u0
    )
  )
)

(define-private (aggregate-scores (validator-index uint) (acc { impact-id: uint, total-score: uint, count: uint }))
  (let
    (
      (mock-validator 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
      (report (map-get? validator-reports { impact-id: (get impact-id acc), validator: mock-validator }))
    )
    (match report
      some-report (merge acc { 
        total-score: (+ (get total-score acc) (+ (get damage-score some-report) (get infrastructure-score some-report))),
        count: (+ (get count acc) u1)
      })
      acc
    )
  )
)

(define-private (update-region-priority (region (string-ascii 100)) (impact-score uint))
  (let
    (
      (priority-level (if (> impact-score u150) u1 (if (> impact-score u100) u2 u3)))
      (allocation-pct (if (> impact-score u150) u40 (if (> impact-score u100) u25 u15)))
    )
    (map-set region-priorities
      { region: region }
      {
        priority-level: priority-level,
        allocation-percentage: allocation-pct,
        last-updated: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-read-only (get-impact-assessment (impact-id uint))
  (map-get? impact-assessments { impact-id: impact-id })
)

(define-read-only (get-region-priority (region (string-ascii 100)))
  (map-get? region-priorities { region: region })
)

(define-read-only (get-validator-report (impact-id uint) (validator principal))
  (map-get? validator-reports { impact-id: impact-id, validator: validator })
)
