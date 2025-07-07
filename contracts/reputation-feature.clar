(define-constant REPUTATION_TIMELY_CONTRIBUTION 10)
(define-constant REPUTATION_CIRCLE_COMPLETION 50)
(define-constant REPUTATION_MISSED_CONTRIBUTION -25)
(define-constant REPUTATION_CIRCLE_ABANDONMENT -100)


(define-constant ERR_UNAUTHORIZED u401)
(define-constant ERR_INVALID_MEMBER u402)
 
(define-map member-reputation
  principal
  {
    total-score: int,
    circles-completed: uint,
    total-contributions: uint,
    missed-contributions: uint,
    reliability-rating: uint
  }
)

(define-map circle-reputation-events
  { circle-id: uint, member: principal }
  {
    contributions-made: uint,
    contributions-missed: uint,
    completed-full-cycle: bool,
    abandoned-circle: bool
  }
)

(define-public (update-member-reputation (member principal) (points int))
  (if (is-eq member tx-sender)
    (begin
      (let
        (
          (current-rep (default-to { total-score: 0, circles-completed: u0, total-contributions: u0, missed-contributions: u0, reliability-rating: u0 } 
                                    (map-get? member-reputation member)))
          (new-score (+ (get total-score current-rep) points))
        )
        (map-set member-reputation member
          (merge current-rep { total-score: new-score })
        )
      )
      (ok true)
    )
    (err ERR_UNAUTHORIZED)
  )
)

(define-public (record-contribution-reputation (circle-id uint) (member principal) (on-time bool))
  (let
    (
      (current-rep (default-to { total-score: 0, circles-completed: u0, total-contributions: u0, missed-contributions: u0, reliability-rating: u0 } 
                                (map-get? member-reputation member)))
      (circle-event (default-to { contributions-made: u0, contributions-missed: u0, completed-full-cycle: false, abandoned-circle: false }
                                 (map-get? circle-reputation-events { circle-id: circle-id, member: member })))
    )
    (if on-time
      (begin
        (try! (update-member-reputation member REPUTATION_TIMELY_CONTRIBUTION))
        (map-set member-reputation member
          (merge current-rep { total-contributions: (+ (get total-contributions current-rep) u1) })
        )
        (map-set circle-reputation-events { circle-id: circle-id, member: member }
          (merge circle-event { contributions-made: (+ (get contributions-made circle-event) u1) })
        )
      )
      (begin
        (try! (update-member-reputation member REPUTATION_MISSED_CONTRIBUTION))
        (map-set member-reputation member
          (merge current-rep { missed-contributions: (+ (get missed-contributions current-rep) u1) })
        )
        (map-set circle-reputation-events { circle-id: circle-id, member: member }
          (merge circle-event { contributions-missed: (+ (get contributions-missed circle-event) u1) })
        )
      )
    )
    (ok true)
  )
)

(define-public (mark-circle-completion (circle-id uint) (member principal))
  (let
    (
      (current-rep (default-to { total-score: 0, circles-completed: u0, total-contributions: u0, missed-contributions: u0, reliability-rating: u0 } 
                                (map-get? member-reputation member)))
      (circle-event (default-to { contributions-made: u0, contributions-missed: u0, completed-full-cycle: false, abandoned-circle: false }
                                 (map-get? circle-reputation-events { circle-id: circle-id, member: member })))
    )
    (try! (update-member-reputation member REPUTATION_CIRCLE_COMPLETION))
    (map-set member-reputation member
      (merge current-rep { circles-completed: (+ (get circles-completed current-rep) u1) })
    )
    (map-set circle-reputation-events { circle-id: circle-id, member: member }
      (merge circle-event { completed-full-cycle: true })
    )
    (ok true)
  )
)

(define-read-only (get-member-reputation (member principal))
  (map-get? member-reputation member)
)

(define-read-only (calculate-reliability-rating (member principal))
  (match (map-get? member-reputation member)
    rep (let
      (
        (total-contributions (get total-contributions rep))
        (missed-contributions (get missed-contributions rep))
        (total-attempts (+ total-contributions missed-contributions))
      )
      (if (> total-attempts u0)
        (/ (* total-contributions u100) total-attempts)
        u100
      )
    )
    u0
  )
)

(define-read-only (get-reputation-tier (member principal))
  (match (map-get? member-reputation member)
    rep (let ((score (get total-score rep)))
      (if (>= score 500) "platinum"
        (if (>= score 200) "gold"
          (if (>= score 50) "silver"
            (if (>= score 0) "bronze" "restricted")
          )
        )
      )
    )
    "unrated"
  )
)

(define-read-only (is-member-trustworthy (member principal))
  (let ((reliability (calculate-reliability-rating member)))
    (>= reliability u75)
  )
)
