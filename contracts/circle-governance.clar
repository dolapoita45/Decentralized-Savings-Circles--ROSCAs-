(define-constant ERR_NOT_MEMBER (err u300))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u301))
(define-constant ERR_ALREADY_VOTED (err u302))
(define-constant ERR_VOTING_ENDED (err u303))
(define-constant ERR_INSUFFICIENT_VOTES (err u304))
(define-constant ERR_PROPOSAL_EXECUTED (err u305))

(define-data-var proposal-counter uint u0)
(define-data-var voting-duration uint u144)

(define-map governance-proposals
  uint
  {
    circle-id: uint,
    proposer: principal,
    proposal-type: (string-ascii 20),
    target-value: uint,
    description: (string-utf8 200),
    votes-for: uint,
    votes-against: uint,
    start-block: uint,
    executed: bool,
    quorum-required: uint
  }
)

(define-map member-votes
  { proposal-id: uint, voter: principal }
  { vote: bool, voting-power: uint }
)

(define-public (create-proposal (circle-id uint) (proposal-type (string-ascii 20)) (target-value uint) (description (string-utf8 200)))
  (let
    (
      (proposal-id (+ (var-get proposal-counter) u1))
      (proposer tx-sender)
      (quorum (calculate-quorum circle-id))
    )
    (asserts! (is-circle-member circle-id proposer) ERR_NOT_MEMBER)
    
    (map-set governance-proposals proposal-id
      {
        circle-id: circle-id,
        proposer: proposer,
        proposal-type: proposal-type,
        target-value: target-value,
        description: description,
        votes-for: u0,
        votes-against: u0,
        start-block: stacks-block-height,
        executed: false,
        quorum-required: quorum
      }
    )
    
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let
    (
      (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (voter tx-sender)
      (voting-power (get-voting-power (get circle-id proposal) voter))
    )
    (asserts! (is-circle-member (get circle-id proposal) voter) ERR_NOT_MEMBER)
    (asserts! (is-none (map-get? member-votes { proposal-id: proposal-id, voter: voter })) ERR_ALREADY_VOTED)
    (asserts! (< stacks-block-height (+ (get start-block proposal) (var-get voting-duration))) ERR_VOTING_ENDED)
    
    (map-set member-votes { proposal-id: proposal-id, voter: voter }
      { vote: vote-for, voting-power: voting-power }
    )
    
    (map-set governance-proposals proposal-id
      (if vote-for
        (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) })
        (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })
      )
    )
    
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let
    (
      (proposal (unwrap! (map-get? governance-proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
      (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
    )
    (asserts! (>= stacks-block-height (+ (get start-block proposal) (var-get voting-duration))) ERR_VOTING_ENDED)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_EXECUTED)
    (asserts! (>= total-votes (get quorum-required proposal)) ERR_INSUFFICIENT_VOTES)
    (asserts! (> (get votes-for proposal) (get votes-against proposal)) ERR_INSUFFICIENT_VOTES)
    
    (map-set governance-proposals proposal-id
      (merge proposal { executed: true })
    )
    
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? governance-proposals proposal-id)
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? member-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (calculate-quorum (circle-id uint))
  (let ((member-count (get-circle-member-count circle-id)))
    (/ (* member-count u51) u100)
  )
)

(define-read-only (get-voting-power (circle-id uint) (member principal))
  u1
)

(define-read-only (is-circle-member (circle-id uint) (member principal))
  (is-some (contract-call? .Decentralized-Savings-Circles get-member-info circle-id member))
)

(define-read-only (get-circle-member-count (circle-id uint))
  (match (contract-call? .Decentralized-Savings-Circles get-circle circle-id)
    circle (get current-members circle)
    u0
  )
)
