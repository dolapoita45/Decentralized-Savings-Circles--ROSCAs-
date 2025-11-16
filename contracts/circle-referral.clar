(define-constant ERR_SELF_REFERRAL (err u600))
(define-constant ERR_ALREADY_REFERRED (err u601))
(define-constant ERR_REFERRER_NOT_FOUND (err u602))
(define-constant ERR_INVALID_BONUS (err u603))

(define-constant REFERRAL_BONUS_REFERRER u1000)
(define-constant REFERRAL_BONUS_REFEREE u500)
(define-constant TIER_BRONZE_THRESHOLD u5)
(define-constant TIER_SILVER_THRESHOLD u15)
(define-constant TIER_GOLD_THRESHOLD u50)
(define-constant TIER_PLATINUM_THRESHOLD u100)

(define-data-var total-referrals uint u0)
(define-data-var bonus-pool-distributed uint u0)

(define-map referral-relationships
  principal
  {
    referrer: (optional principal),
    referral-code: (string-ascii 20),
    total-referred: uint,
    successful-referrals: uint,
    total-bonus-earned: uint,
    referrer-tier: (string-ascii 10),
    network-size: uint
  }
)

(define-map referred-members
  principal
  {
    referred-by: principal,
    joined-at-block: uint,
    first-contribution-made: bool,
    bonus-claimed: bool,
    circles-joined: uint
  }
)

(define-map referral-tier-stats
  (string-ascii 10)
  {
    total-members: uint,
    total-network-size: uint,
    bonus-multiplier: uint
  }
)

(define-public (register-referral (referrer principal))
  (let
    (
      (referee tx-sender)
      (referrer-data (unwrap! (map-get? referral-relationships referrer) ERR_REFERRER_NOT_FOUND))
    )
    (asserts! (not (is-eq referee referrer)) ERR_SELF_REFERRAL)
    (asserts! (is-none (map-get? referred-members referee)) ERR_ALREADY_REFERRED)
    
    (map-set referred-members referee
      {
        referred-by: referrer,
        joined-at-block: stacks-block-height,
        first-contribution-made: false,
        bonus-claimed: false,
        circles-joined: u0
      }
    )
    
    (map-set referral-relationships referrer
      (merge referrer-data {
        total-referred: (+ (get total-referred referrer-data) u1),
        network-size: (+ (get network-size referrer-data) u1)
      })
    )
    
    (var-set total-referrals (+ (var-get total-referrals) u1))
    (ok true)
  )
)

(define-public (claim-referral-bonus (referee principal))
  (let
    (
      (referee-data (unwrap! (map-get? referred-members referee) ERR_REFERRER_NOT_FOUND))
      (referrer (get referred-by referee-data))
      (referrer-data (unwrap! (map-get? referral-relationships referrer) ERR_REFERRER_NOT_FOUND))
    )
    (asserts! (get first-contribution-made referee-data) ERR_INVALID_BONUS)
    (asserts! (not (get bonus-claimed referee-data)) ERR_INVALID_BONUS)
    
    (let
      (
        (tier-multiplier (get-tier-multiplier (get referrer-tier referrer-data)))
        (referrer-bonus (* REFERRAL_BONUS_REFERRER tier-multiplier))
        (referee-bonus REFERRAL_BONUS_REFEREE)
      )
      
      (map-set referred-members referee
        (merge referee-data { bonus-claimed: true })
      )
      
      (map-set referral-relationships referrer
        (merge referrer-data {
          successful-referrals: (+ (get successful-referrals referrer-data) u1),
          total-bonus-earned: (+ (get total-bonus-earned referrer-data) referrer-bonus),
          referrer-tier: (update-tier (+ (get successful-referrals referrer-data) u1))
        })
      )
      
      (var-set bonus-pool-distributed (+ (var-get bonus-pool-distributed) (+ referrer-bonus referee-bonus)))
      (ok { referrer-bonus: referrer-bonus, referee-bonus: referee-bonus })
    )
  )
)

(define-public (initialize-referrer (referral-code (string-ascii 20)))
  (let ((member tx-sender))
    (map-set referral-relationships member
      {
        referrer: none,
        referral-code: referral-code,
        total-referred: u0,
        successful-referrals: u0,
        total-bonus-earned: u0,
        referrer-tier: "none",
        network-size: u0
      }
    )
    (ok true)
  )
)

(define-read-only (get-referrer-stats (referrer principal))
  (map-get? referral-relationships referrer)
)

(define-read-only (get-referee-info (referee principal))
  (map-get? referred-members referee)
)

(define-read-only (update-tier (successful-refs uint))
  (if (>= successful-refs TIER_PLATINUM_THRESHOLD) "platinum"
    (if (>= successful-refs TIER_GOLD_THRESHOLD) "gold"
      (if (>= successful-refs TIER_SILVER_THRESHOLD) "silver"
        (if (>= successful-refs TIER_BRONZE_THRESHOLD) "bronze" "none")
      )
    )
  )
)

(define-read-only (get-tier-multiplier (tier (string-ascii 10)))
  (if (is-eq tier "platinum") u4
    (if (is-eq tier "gold") u3
      (if (is-eq tier "silver") u2
        (if (is-eq tier "bronze") u1 u1)
      )
    )
  )
)

(define-read-only (get-network-stats)
  {
    total-referrals: (var-get total-referrals),
    bonus-distributed: (var-get bonus-pool-distributed)
  }
)
