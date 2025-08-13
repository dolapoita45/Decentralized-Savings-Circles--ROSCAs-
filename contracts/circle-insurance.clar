(define-constant ERR_INSUFFICIENT_COVERAGE (err u200))
(define-constant ERR_INVALID_PREMIUM (err u201))
(define-constant ERR_CLAIM_NOT_VALID (err u202))
(define-constant ERR_ALREADY_INSURED (err u203))
(define-constant ERR_NOT_INSURED (err u204))

(define-data-var insurance-pool-balance uint u0)
(define-data-var base-premium-rate uint u5)
(define-data-var coverage-multiplier uint u150)

(define-map circle-insurance
  uint
  {
    total-premium-collected: uint,
    insured-members: uint,
    coverage-per-member: uint,
    claims-paid: uint,
    is-active: bool
  }
)

(define-map member-insurance
  { circle-id: uint, member: principal }
  {
    premium-paid: uint,
    coverage-amount: uint,
    is-covered: bool,
    claims-made: uint
  }
)

(define-map insurance-claims
  { circle-id: uint, cycle: uint, defaulter: principal }
  {
    claim-amount: uint,
    claimant: principal,
    is-processed: bool,
    payout-amount: uint
  }
)

(define-public (purchase-insurance (circle-id uint))
  (let
    (
      (member tx-sender)
      (premium (calculate-premium circle-id))
      (coverage (calculate-coverage premium))
      (circle-insurance-data (default-to 
        { total-premium-collected: u0, insured-members: u0, coverage-per-member: u0, claims-paid: u0, is-active: true }
        (map-get? circle-insurance circle-id)))
    )
    (asserts! (> premium u0) ERR_INVALID_PREMIUM)
    (asserts! (is-none (map-get? member-insurance { circle-id: circle-id, member: member })) ERR_ALREADY_INSURED)
    (asserts! (>= (stx-get-balance member) premium) ERR_INSUFFICIENT_COVERAGE)
    
    (try! (stx-transfer? premium member (as-contract tx-sender)))
    
    (map-set member-insurance { circle-id: circle-id, member: member }
      {
        premium-paid: premium,
        coverage-amount: coverage,
        is-covered: true,
        claims-made: u0
      }
    )
    
    (map-set circle-insurance circle-id
      {
        total-premium-collected: (+ (get total-premium-collected circle-insurance-data) premium),
        insured-members: (+ (get insured-members circle-insurance-data) u1),
        coverage-per-member: coverage,
        claims-paid: (get claims-paid circle-insurance-data),
        is-active: true
      }
    )
    
    (var-set insurance-pool-balance (+ (var-get insurance-pool-balance) premium))
    (ok coverage)
  )
)

(define-public (file-insurance-claim (circle-id uint) (cycle uint) (defaulter principal))
  (let
    (
      (claimant tx-sender)
      (member-coverage (unwrap! (map-get? member-insurance { circle-id: circle-id, member: claimant }) ERR_NOT_INSURED))
      (claim-amount (get coverage-amount member-coverage))
      (pool-balance (var-get insurance-pool-balance))
    )
    (asserts! (get is-covered member-coverage) ERR_NOT_INSURED)
    (asserts! (>= pool-balance claim-amount) ERR_INSUFFICIENT_COVERAGE)
    (asserts! (is-none (map-get? insurance-claims { circle-id: circle-id, cycle: cycle, defaulter: defaulter })) ERR_CLAIM_NOT_VALID)
    
    (try! (as-contract (stx-transfer? claim-amount tx-sender claimant)))
    
    (map-set insurance-claims { circle-id: circle-id, cycle: cycle, defaulter: defaulter }
      {
        claim-amount: claim-amount,
        claimant: claimant,
        is-processed: true,
        payout-amount: claim-amount
      }
    )
    
    (map-set member-insurance { circle-id: circle-id, member: claimant }
      (merge member-coverage { claims-made: (+ (get claims-made member-coverage) u1) })
    )
    
    (var-set insurance-pool-balance (- pool-balance claim-amount))
    (ok claim-amount)
  )
)

(define-read-only (calculate-premium (circle-id uint))
  (* (var-get base-premium-rate) u1000000)
)

(define-read-only (calculate-coverage (premium uint))
  (/ (* premium (var-get coverage-multiplier)) u100)
)

(define-read-only (get-insurance-status (circle-id uint) (member principal))
  (map-get? member-insurance { circle-id: circle-id, member: member })
)

(define-read-only (get-circle-insurance-info (circle-id uint))
  (map-get? circle-insurance circle-id)
)

(define-read-only (get-pool-balance)
  (var-get insurance-pool-balance)
)