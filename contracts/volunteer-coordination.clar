(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INVALID_TASK (err u301))
(define-constant ERR_TASK_COMPLETED (err u302))
(define-constant ERR_INSUFFICIENT_REWARD (err u303))
(define-constant ERR_ALREADY_ASSIGNED (err u304))

(define-data-var next-task-id uint u1)
(define-data-var total-rewards-pool uint u0)

(define-map volunteer-tasks
  { task-id: uint }
  {
    disaster-id: uint,
    organization: principal,
    title: (string-ascii 100),
    reward-amount: uint,
    assigned-volunteer: (optional principal),
    is-completed: bool,
    verification-required: bool,
    created-at: uint,
    completed-at: (optional uint)
  }
)

(define-map volunteer-profiles
  { volunteer: principal }
  {
    total-tasks-completed: uint,
    reputation-score: uint,
    total-earnings: uint,
    is-active: bool
  }
)

(define-map organization-registry
  { organization: principal }
  {
    tasks-posted: uint,
    total-rewards-funded: uint,
    reputation: uint,
    is-verified: bool
  }
)

(define-public (register-organization)
  (begin
    (map-set organization-registry
      { organization: tx-sender }
      {
        tasks-posted: u0,
        total-rewards-funded: u0,
        reputation: u50,
        is-verified: true
      }
    )
    (ok true)
  )
)

(define-public (register-volunteer)
  (begin
    (map-set volunteer-profiles
      { volunteer: tx-sender }
      {
        total-tasks-completed: u0,
        reputation-score: u0,
        total-earnings: u0,
        is-active: true
      }
    )
    (ok true)
  )
)

(define-public (post-task 
  (disaster-id uint)
  (title (string-ascii 100))
  (reward-amount uint)
  (verification-required bool))
  (let
    (
      (task-id (var-get next-task-id))
      (org-info (map-get? organization-registry { organization: tx-sender }))
    )
    (asserts! (is-some org-info) ERR_UNAUTHORIZED)
    (asserts! (> reward-amount u0) ERR_INSUFFICIENT_REWARD)
    (try! (stx-transfer? reward-amount tx-sender (as-contract tx-sender)))
    
    (map-set volunteer-tasks
      { task-id: task-id }
      {
        disaster-id: disaster-id,
        organization: tx-sender,
        title: title,
        reward-amount: reward-amount,
        assigned-volunteer: none,
        is-completed: false,
        verification-required: verification-required,
        created-at: stacks-block-height,
        completed-at: none
      }
    )
    
    (var-set next-task-id (+ task-id u1))
    (var-set total-rewards-pool (+ (var-get total-rewards-pool) reward-amount))
    (ok task-id)
  )
)

(define-public (accept-task (task-id uint))
  (let
    (
      (task-info (unwrap! (map-get? volunteer-tasks { task-id: task-id }) ERR_INVALID_TASK))
      (volunteer-info (map-get? volunteer-profiles { volunteer: tx-sender }))
    )
    (asserts! (is-some volunteer-info) ERR_UNAUTHORIZED)
    (asserts! (is-none (get assigned-volunteer task-info)) ERR_ALREADY_ASSIGNED)
    (asserts! (not (get is-completed task-info)) ERR_TASK_COMPLETED)
    
    (map-set volunteer-tasks
      { task-id: task-id }
      (merge task-info { assigned-volunteer: (some tx-sender) })
    )
    (ok true)
  )
)

(define-public (complete-task (task-id uint))
  (let
    (
      (task-info (unwrap! (map-get? volunteer-tasks { task-id: task-id }) ERR_INVALID_TASK))
      (volunteer-info (unwrap! (map-get? volunteer-profiles { volunteer: tx-sender }) ERR_UNAUTHORIZED))
      (assigned-volunteer (get assigned-volunteer task-info))
    )
    (asserts! (is-eq (some tx-sender) assigned-volunteer) ERR_UNAUTHORIZED)
    (asserts! (not (get is-completed task-info)) ERR_TASK_COMPLETED)
    
    (map-set volunteer-tasks
      { task-id: task-id }
      (merge task-info 
        { 
          is-completed: true,
          completed-at: (some stacks-block-height)
        }
      )
    )
    
    (try! (as-contract (stx-transfer? (get reward-amount task-info) tx-sender tx-sender)))
    
    (map-set volunteer-profiles
      { volunteer: tx-sender }
      (merge volunteer-info
        {
          total-tasks-completed: (+ (get total-tasks-completed volunteer-info) u1),
          reputation-score: (+ (get reputation-score volunteer-info) u10),
          total-earnings: (+ (get total-earnings volunteer-info) (get reward-amount task-info))
        }
      )
    )
    
    (var-set total-rewards-pool (- (var-get total-rewards-pool) (get reward-amount task-info)))
    (ok (get reward-amount task-info))
  )
)

(define-read-only (get-task-info (task-id uint))
  (map-get? volunteer-tasks { task-id: task-id })
)

(define-read-only (get-volunteer-profile (volunteer principal))
  (map-get? volunteer-profiles { volunteer: volunteer })
)

(define-read-only (get-organization-info (organization principal))
  (map-get? organization-registry { organization: organization })
)

(define-read-only (get-total-rewards-pool)
  (var-get total-rewards-pool)
)
