(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_CIRCLE_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_MEMBER (err u102))
(define-constant ERR_NOT_MEMBER (err u103))
(define-constant ERR_CIRCLE_FULL (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_CONTRIBUTION_ALREADY_MADE (err u106))
(define-constant ERR_CONTRIBUTION_NOT_MADE (err u107))
(define-constant ERR_NOT_RECIPIENT_TURN (err u108))
(define-constant ERR_ALREADY_CLAIMED (err u109))
(define-constant ERR_CIRCLE_NOT_ACTIVE (err u110))
(define-constant ERR_INVALID_AMOUNT (err u111))

(define-data-var circle-counter uint u0)
(define-data-var reward-rate uint u10)

(define-map circles
  uint
  {
    creator: principal,
    contribution-amount: uint,
    max-members: uint,
    current-members: uint,
    cycle-duration: uint,
    current-cycle: uint,
    start-block: uint,
    is-active: bool,
    total-pool: uint
  }
)

(define-map circle-members
  { circle-id: uint, member: principal }
  {
    position: uint,
    has-received: bool,
    last-contribution-cycle: uint
  }
)

(define-map cycle-contributions
  { circle-id: uint, cycle: uint, member: principal }
  { contributed: bool, amount: uint }
)

(define-map member-circles
  principal
  { circles: (list 50 uint) }
)

(define-fungible-token rosca-token)

(define-public (create-circle (contribution-amount uint) (max-members uint) (cycle-duration uint))
  (let
    (
      (circle-id (+ (var-get circle-counter) u1))
      (creator tx-sender)
    )
    (asserts! (> contribution-amount u0) ERR_INVALID_AMOUNT)
    (asserts! (and (> max-members u1) (<= max-members u20)) ERR_INVALID_AMOUNT)
    (asserts! (> cycle-duration u0) ERR_INVALID_AMOUNT)
    
    (map-set circles circle-id
      {
        creator: creator,
        contribution-amount: contribution-amount,
        max-members: max-members,
        current-members: u1,
        cycle-duration: cycle-duration,
        current-cycle: u1,
        start-block: stacks-block-height,
        is-active: true,
        total-pool: u0
      }
    )
    
    (map-set circle-members
      { circle-id: circle-id, member: creator }
      {
        position: u1,
        has-received: false,
        last-contribution-cycle: u0
      }
    )
    
    (update-member-circles creator circle-id)
    (var-set circle-counter circle-id)
    (try! (ft-mint? rosca-token u100 creator))
    (ok circle-id)
  )
)

(define-public (join-circle (circle-id uint))
  (let
    (
      (circle (unwrap! (map-get? circles circle-id) ERR_CIRCLE_NOT_FOUND))
      (member tx-sender)
      (current-members (get current-members circle))
    )
    (asserts! (get is-active circle) ERR_CIRCLE_NOT_ACTIVE)
    (asserts! (is-none (map-get? circle-members { circle-id: circle-id, member: member })) ERR_ALREADY_MEMBER)
    (asserts! (< current-members (get max-members circle)) ERR_CIRCLE_FULL)
    
    (let ((new-position (+ current-members u1)))
      (map-set circle-members
        { circle-id: circle-id, member: member }
        {
          position: new-position,
          has-received: false,
          last-contribution-cycle: u0
        }
      )
      
      (map-set circles circle-id
        (merge circle { current-members: new-position })
      )
      
      (update-member-circles member circle-id)
      (try! (ft-mint? rosca-token u50 member))
      (ok new-position)
    )
  )
)

(define-public (contribute (circle-id uint))
  (let
    (
      (circle (unwrap! (map-get? circles circle-id) ERR_CIRCLE_NOT_FOUND))
      (member tx-sender)
      (current-cycle (get-current-cycle circle-id))
      (contribution-amount (get contribution-amount circle))
      (member-info (unwrap! (map-get? circle-members { circle-id: circle-id, member: member }) ERR_NOT_MEMBER))
    )
    (asserts! (get is-active circle) ERR_CIRCLE_NOT_ACTIVE)
    (asserts! (>= (stx-get-balance member) contribution-amount) ERR_INSUFFICIENT_FUNDS)
    (asserts! (is-none (map-get? cycle-contributions { circle-id: circle-id, cycle: current-cycle, member: member })) ERR_CONTRIBUTION_ALREADY_MADE)
    
    (try! (stx-transfer? contribution-amount member (as-contract tx-sender)))
    
    (map-set cycle-contributions
      { circle-id: circle-id, cycle: current-cycle, member: member }
      { contributed: true, amount: contribution-amount }
    )
    
    (map-set circle-members
      { circle-id: circle-id, member: member }
      (merge member-info { last-contribution-cycle: current-cycle })
    )
    
    (map-set circles circle-id
      (merge circle { total-pool: (+ (get total-pool circle) contribution-amount) })
    )
    
    (try! (ft-mint? rosca-token (* contribution-amount (var-get reward-rate)) member))
    (ok true)
  )
)

(define-public (claim-payout (circle-id uint))
  (let
    (
      (circle (unwrap! (map-get? circles circle-id) ERR_CIRCLE_NOT_FOUND))
      (member tx-sender)
      (current-cycle (get-current-cycle circle-id))
      (member-info (unwrap! (map-get? circle-members { circle-id: circle-id, member: member }) ERR_NOT_MEMBER))
      (recipient-position (get-cycle-recipient-position current-cycle (get max-members circle)))
    )
    (asserts! (get is-active circle) ERR_CIRCLE_NOT_ACTIVE)
    (asserts! (is-eq (get position member-info) recipient-position) ERR_NOT_RECIPIENT_TURN)
    (asserts! (not (get has-received member-info)) ERR_ALREADY_CLAIMED)
    (asserts! (has-contributed-this-cycle circle-id current-cycle member) ERR_CONTRIBUTION_NOT_MADE)
    (asserts! (all-members-contributed circle-id current-cycle) ERR_CONTRIBUTION_NOT_MADE)
    
    (let ((payout-amount (* (get contribution-amount circle) (get current-members circle))))
      (try! (as-contract (stx-transfer? payout-amount tx-sender member)))
      
      (map-set circle-members
        { circle-id: circle-id, member: member }
        (merge member-info { has-received: true })
      )
      
      (map-set circles circle-id
        (merge circle { 
          current-cycle: (+ current-cycle u1),
          total-pool: u0
        })
      )
      
      (try! (ft-mint? rosca-token (* payout-amount u2) member))
      (ok payout-amount)
    )
  )
)

(define-public (set-reward-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set reward-rate new-rate)
    (ok true)
  )
)

(define-read-only (get-circle (circle-id uint))
  (map-get? circles circle-id)
)

(define-read-only (get-member-info (circle-id uint) (member principal))
  (map-get? circle-members { circle-id: circle-id, member: member })
)

(define-read-only (get-contribution-status (circle-id uint) (cycle uint) (member principal))
  (map-get? cycle-contributions { circle-id: circle-id, cycle: cycle, member: member })
)

(define-read-only (get-current-cycle (circle-id uint))
  (match (map-get? circles circle-id)
    circle (let
      (
        (blocks-passed (- stacks-block-height (get start-block circle)))
        (cycles-passed (/ blocks-passed (get cycle-duration circle)))
      )
      (+ (get current-cycle circle) cycles-passed)
    )
    u0
  )
)

(define-read-only (get-cycle-recipient-position (cycle uint) (max-members uint))
  (+ (mod (- cycle u1) max-members) u1)
)

(define-read-only (has-contributed-this-cycle (circle-id uint) (cycle uint) (member principal))
  (is-some (map-get? cycle-contributions { circle-id: circle-id, cycle: cycle, member: member }))
)

(define-read-only (all-members-contributed (circle-id uint) (cycle uint))
  (match (map-get? circles circle-id)
    circle (>= (get total-pool circle) (* (get contribution-amount circle) (get current-members circle)))
    false
  )
)

(define-read-only (get-member-circles (member principal))
  (default-to { circles: (list) } (map-get? member-circles member))
)

(define-read-only (get-rosca-balance (account principal))
  (ft-get-balance rosca-token account)
)

(define-private (update-member-circles (member principal) (circle-id uint))
  (let
    (
      (current-circles (get circles (get-member-circles member)))
      (updated-circles (unwrap-panic (as-max-len? (append current-circles circle-id) u50)))
    )
    (map-set member-circles member { circles: updated-circles })
  )
)
