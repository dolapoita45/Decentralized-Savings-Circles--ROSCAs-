(define-constant ERR_INVALID_CIRCLE (err u500))
(define-constant ERR_NO_MILESTONE_DATA (err u501))
(define-constant ERR_STREAK_BROKEN (err u502))

(define-constant MILESTONE_3_CONTRIBUTIONS u3)
(define-constant MILESTONE_10_CONTRIBUTIONS u10)
(define-constant MILESTONE_25_CONTRIBUTIONS u25)
(define-constant MILESTONE_50_CONTRIBUTIONS u50)

(define-constant STREAK_BONUS_3 u100)
(define-constant STREAK_BONUS_10 u500)
(define-constant STREAK_BONUS_25 u2000)
(define-constant STREAK_BONUS_50 u10000)

(define-map member-milestone-progress
  { circle-id: uint, member: principal }
  {
    contribution-streak: uint,
    longest-streak: uint,
    perfect-cycles: uint,
    total-milestones: uint,
    last-contribution-cycle: uint,
    streak-multiplier: uint,
    lifetime-bonus-earned: uint
  }
)

(define-map milestone-achievements
  { circle-id: uint, member: principal, milestone-level: uint }
  {
    achievement-name: (string-ascii 30),
    achieved-at-block: uint,
    bonus-awarded: uint,
    badge-tier: (string-ascii 10)
  }
)

(define-map circle-milestone-stats
  uint
  {
    top-contributor: principal,
    highest-streak: uint,
    total-milestones-awarded: uint,
    total-bonus-distributed: uint
  }
)

(define-public (record-contribution-milestone (circle-id uint) (current-cycle uint))
  (let
    (
      (member tx-sender)
      (progress (default-to 
        { contribution-streak: u0, longest-streak: u0, perfect-cycles: u0, total-milestones: u0, 
          last-contribution-cycle: u0, streak-multiplier: u100, lifetime-bonus-earned: u0 }
        (map-get? member-milestone-progress { circle-id: circle-id, member: member })))
      (new-streak (calculate-new-streak progress current-cycle))
      (multiplier (calculate-streak-multiplier new-streak))
      (bonus (check-milestone-bonus new-streak))
    )
    
    (map-set member-milestone-progress { circle-id: circle-id, member: member }
      {
        contribution-streak: new-streak,
        longest-streak: (if (> new-streak (get longest-streak progress)) new-streak (get longest-streak progress)),
        perfect-cycles: (get perfect-cycles progress),
        total-milestones: (if (> bonus u0) (+ (get total-milestones progress) u1) (get total-milestones progress)),
        last-contribution-cycle: current-cycle,
        streak-multiplier: multiplier,
        lifetime-bonus-earned: (+ (get lifetime-bonus-earned progress) bonus)
      }
    )
    
    (and (> bonus u0) (is-ok (award-milestone-badge circle-id member new-streak bonus)))
    
    (unwrap! (update-circle-stats circle-id member new-streak bonus) (ok { streak: new-streak, bonus: bonus, multiplier: multiplier }))
    (ok { streak: new-streak, bonus: bonus, multiplier: multiplier })
  )
)

(define-public (claim-perfect-attendance-bonus (circle-id uint))
  (let
    (
      (member tx-sender)
      (progress (unwrap! (map-get? member-milestone-progress { circle-id: circle-id, member: member }) ERR_NO_MILESTONE_DATA))
      (attendance-bonus (* (get perfect-cycles progress) u1000))
    )
    
    (map-set member-milestone-progress { circle-id: circle-id, member: member }
      (merge progress { 
        perfect-cycles: (+ (get perfect-cycles progress) u1),
        lifetime-bonus-earned: (+ (get lifetime-bonus-earned progress) attendance-bonus)
      })
    )
    
    (ok attendance-bonus)
  )
)

(define-private (calculate-new-streak (progress (tuple (contribution-streak uint) (longest-streak uint) (perfect-cycles uint) (total-milestones uint) (last-contribution-cycle uint) (streak-multiplier uint) (lifetime-bonus-earned uint))) (current-cycle uint))
  (if (is-eq (+ (get last-contribution-cycle progress) u1) current-cycle)
    (+ (get contribution-streak progress) u1)
    u1
  )
)

(define-private (calculate-streak-multiplier (streak uint))
  (if (>= streak u50) u500
    (if (>= streak u25) u300
      (if (>= streak u10) u200
        (if (>= streak u3) u150 u100)
      )
    )
  )
)

(define-private (check-milestone-bonus (streak uint))
  (if (is-eq streak MILESTONE_50_CONTRIBUTIONS) STREAK_BONUS_50
    (if (is-eq streak MILESTONE_25_CONTRIBUTIONS) STREAK_BONUS_25
      (if (is-eq streak MILESTONE_10_CONTRIBUTIONS) STREAK_BONUS_10
        (if (is-eq streak MILESTONE_3_CONTRIBUTIONS) STREAK_BONUS_3 u0)
      )
    )
  )
)

(define-private (award-milestone-badge (circle-id uint) (member principal) (streak uint) (bonus uint))
  (let ((tier (get-badge-tier streak)))
    (map-set milestone-achievements { circle-id: circle-id, member: member, milestone-level: streak }
      {
        achievement-name: tier,
        achieved-at-block: stacks-block-height,
        bonus-awarded: bonus,
        badge-tier: tier
      }
    )
    (ok true)
  )
)

(define-private (update-circle-stats (circle-id uint) (member principal) (streak uint) (bonus uint))
  (let
    (
      (stats (default-to 
        { top-contributor: member, highest-streak: u0, total-milestones-awarded: u0, total-bonus-distributed: u0 }
        (map-get? circle-milestone-stats circle-id)))
    )
    (map-set circle-milestone-stats circle-id
      {
        top-contributor: (if (> streak (get highest-streak stats)) member (get top-contributor stats)),
        highest-streak: (if (> streak (get highest-streak stats)) streak (get highest-streak stats)),
        total-milestones-awarded: (if (> bonus u0) (+ (get total-milestones-awarded stats) u1) (get total-milestones-awarded stats)),
        total-bonus-distributed: (+ (get total-bonus-distributed stats) bonus)
      }
    )
    (ok true)
  )
)

(define-read-only (get-badge-tier (streak uint))
  (if (>= streak u50) "legendary"
    (if (>= streak u25) "epic"
      (if (>= streak u10) "rare"
        (if (>= streak u3) "common" "none")
      )
    )
  )
)

(define-read-only (get-member-achievements (circle-id uint) (member principal))
  (map-get? member-milestone-progress { circle-id: circle-id, member: member })
)

(define-read-only (get-milestone-badge (circle-id uint) (member principal) (level uint))
  (map-get? milestone-achievements { circle-id: circle-id, member: member, milestone-level: level })
)

(define-read-only (get-circle-leaderboard (circle-id uint))
  (map-get? circle-milestone-stats circle-id)
)

(define-read-only (calculate-projected-bonus (current-streak uint))
  (let ((next-milestone (get-next-milestone current-streak)))
    (if (is-eq next-milestone u50) STREAK_BONUS_50
      (if (is-eq next-milestone u25) STREAK_BONUS_25
        (if (is-eq next-milestone u10) STREAK_BONUS_10
          (if (is-eq next-milestone u3) STREAK_BONUS_3 u0)
        )
      )
    )
  )
)

(define-read-only (get-next-milestone (streak uint))
  (if (< streak u3) u3
    (if (< streak u10) u10
      (if (< streak u25) u25
        (if (< streak u50) u50 u100)
      )
    )
  )
)
