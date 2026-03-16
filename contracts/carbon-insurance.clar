;; OffsetDAO - Carbon Credit Insurance Protocol
;; Protects carbon offset buyers from fraudulent carbon credits

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-OFFSET (err u102))
(define-constant ERR-ALREADY-REGISTERED (err u103))
(define-constant ERR-NOT-FOUND (err u104))
(define-constant ERR-CLAIM-EXISTS (err u105))
(define-constant ERR-VOTING-ACTIVE (err u106))
(define-constant ERR-VOTING-ENDED (err u107))
(define-constant ERR-ALREADY-VOTED (err u108))
(define-constant ERR-CLAIM-NOT-APPROVED (err u109))
(define-constant ERR-ALREADY-EXECUTED (err u110))
(define-constant ERR-WITHDRAWAL-LOCKED (err u111))
(define-constant ERR-NO-POOL-SHARE (err u112))
(define-constant ERR-INVALID-AMOUNT (err u113))
(define-constant ERR-POOL-UNDERFUNDED (err u114))

;; Premium rate: 3% of offset value
(define-constant PREMIUM-RATE u3)
(define-constant PREMIUM-DENOMINATOR u100)

;; Claim approval threshold: 66%
(define-constant APPROVAL-THRESHOLD u66)

;; Lock period for pool withdrawals: 30 days (in blocks, ~144 blocks/day)
(define-constant WITHDRAWAL-LOCK-PERIOD u4320)

;; Voting period: 7 days in blocks
(define-constant VOTING-PERIOD u1008)

;; Data Variables
(define-data-var total-pool-balance uint u0)
(define-data-var next-offset-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var total-offsets-registered uint u0)
(define-data-var total-claims-filed uint u0)
(define-data-var total-claims-approved uint u0)
(define-data-var total-payouts uint u0)

;; Data Maps

;; Pool provider data
(define-map pool-contributions
  principal
  {
    amount: uint,
    deposit-height: uint,
    last-withdrawal-height: uint
  }
)

;; Carbon offset registrations
(define-map offset-registry
  uint
  {
    owner: principal,
    project-id: (string-ascii 64),
    quantity: uint,
    value: uint,
    premium-paid: uint,
    registration-height: uint,
    verified: bool,
    insured: bool
  }
)

;; User's registered offsets
(define-map user-offsets
  principal
  (list 100 uint)
)

;; Claim data
(define-map claims
  uint
  {
    offset-id: uint,
    claimant: principal,
    amount: uint,
    evidence-hash: (string-ascii 64),
    filing-height: uint,
    voting-end-height: uint,
    votes-for: uint,
    votes-against: uint,
    total-voting-power: uint,
    executed: bool,
    approved: bool
  }
)

;; Track who voted on which claim
(define-map claim-votes
  { claim-id: uint, voter: principal }
  { vote: bool, power: uint }
)

;; Read-only functions

(define-read-only (get-pool-balance)
  (ok (var-get total-pool-balance))
)

(define-read-only (get-user-pool-share (user principal))
  (ok (get amount (default-to 
    { amount: u0, deposit-height: u0, last-withdrawal-height: u0 }
    (map-get? pool-contributions user)
  )))
)

(define-read-only (get-offset-details (offset-id uint))
  (ok (map-get? offset-registry offset-id))
)

(define-read-only (get-user-offsets (user principal))
  (ok (default-to (list) (map-get? user-offsets user)))
)

(define-read-only (get-claim-details (claim-id uint))
  (ok (map-get? claims claim-id))
)

(define-read-only (get-claim-vote (claim-id uint) (voter principal))
  (ok (map-get? claim-votes { claim-id: claim-id, voter: voter }))
)

(define-read-only (get-total-statistics)
  (ok {
    total-pool: (var-get total-pool-balance),
    total-offsets: (var-get total-offsets-registered),
    total-claims: (var-get total-claims-filed),
    approved-claims: (var-get total-claims-approved),
    total-payouts: (var-get total-payouts)
  })
)

(define-read-only (calculate-premium (offset-value uint))
  (ok (/ (* offset-value PREMIUM-RATE) PREMIUM-DENOMINATOR))
)

(define-read-only (can-withdraw (user principal) (current-height uint))
  (let (
    (contribution (map-get? pool-contributions user))
  )
    (match contribution
      pool-data
        (ok (>= current-height 
          (+ (get last-withdrawal-height pool-data) WITHDRAWAL-LOCK-PERIOD)))
      (ok false)
    )
  )
)

(define-read-only (get-claim-approval-percentage (claim-id uint))
  (match (map-get? claims claim-id)
    claim-data
      (if (> (get total-voting-power claim-data) u0)
        (ok (/ (* (get votes-for claim-data) u100) (get total-voting-power claim-data)))
        (ok u0)
      )
    (ok u0)
  )
)

;; Public functions

;; Pool management functions

(define-public (deposit-to-pool (amount uint))
  (let (
    (current-contribution (default-to 
      { amount: u0, deposit-height: u0, last-withdrawal-height: u0 }
      (map-get? pool-contributions tx-sender)
    ))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    (map-set pool-contributions
      tx-sender
      {
        amount: (+ (get amount current-contribution) amount),
        deposit-height: (if (is-eq (get deposit-height current-contribution) u0)
          burn-block-height
          (get deposit-height current-contribution)
        ),
        last-withdrawal-height: (get last-withdrawal-height current-contribution)
      }
    )
    
    (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
    (ok true)
  )
)

(define-public (withdraw-from-pool (amount uint))
  (let (
    (contribution (unwrap! (map-get? pool-contributions tx-sender) ERR-NO-POOL-SHARE))
    (user-amount (get amount contribution))
  )
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= amount user-amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (>= burn-block-height 
      (+ (get last-withdrawal-height contribution) WITHDRAWAL-LOCK-PERIOD)) 
      ERR-WITHDRAWAL-LOCKED)
    
    (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))
    
    (if (is-eq amount user-amount)
      (map-delete pool-contributions tx-sender)
      (map-set pool-contributions
        tx-sender
        {
          amount: (- user-amount amount),
          deposit-height: (get deposit-height contribution),
          last-withdrawal-height: burn-block-height
        }
      )
    )
    
    (var-set total-pool-balance (- (var-get total-pool-balance) amount))
    (ok true)
  )
)

;; Offset insurance functions

(define-public (register-offset 
  (project-id (string-ascii 64))
  (quantity uint)
  (value uint)
)
  (let (
    (offset-id (var-get next-offset-id))
    (premium (/ (* value PREMIUM-RATE) PREMIUM-DENOMINATOR))
    (user-offset-list (default-to (list) (map-get? user-offsets tx-sender)))
  )
    (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
    (asserts! (> value u0) ERR-INVALID-AMOUNT)
    (asserts! (> premium u0) ERR-INVALID-AMOUNT)
    
    ;; Transfer premium to pool
    (try! (stx-transfer? premium tx-sender (as-contract tx-sender)))
    
    ;; Register the offset
    (map-set offset-registry
      offset-id
      {
        owner: tx-sender,
        project-id: project-id,
        quantity: quantity,
        value: value,
        premium-paid: premium,
        registration-height: burn-block-height,
        verified: true,
        insured: true
      }
    )
    
    ;; Update user's offset list
    (map-set user-offsets
      tx-sender
      (unwrap! (as-max-len? (append user-offset-list offset-id) u100) ERR-INVALID-OFFSET)
    )
    
    ;; Update counters
    (var-set total-pool-balance (+ (var-get total-pool-balance) premium))
    (var-set next-offset-id (+ offset-id u1))
    (var-set total-offsets-registered (+ (var-get total-offsets-registered) u1))
    
    (ok offset-id)
  )
)

(define-public (file-claim 
  (offset-id uint)
  (evidence-hash (string-ascii 64))
)
  (let (
    (offset (unwrap! (map-get? offset-registry offset-id) ERR-NOT-FOUND))
    (claim-id (var-get next-claim-id))
  )
    (asserts! (is-eq (get owner offset) tx-sender) ERR-UNAUTHORIZED)
    (asserts! (get insured offset) ERR-INVALID-OFFSET)
    
    ;; Create claim
    (map-set claims
      claim-id
      {
        offset-id: offset-id,
        claimant: tx-sender,
        amount: (get value offset),
        evidence-hash: evidence-hash,
        filing-height: burn-block-height,
        voting-end-height: (+ burn-block-height VOTING-PERIOD),
        votes-for: u0,
        votes-against: u0,
        total-voting-power: u0,
        executed: false,
        approved: false
      }
    )
    
    ;; Update counters
    (var-set next-claim-id (+ claim-id u1))
    (var-set total-claims-filed (+ (var-get total-claims-filed) u1))
    
    (ok claim-id)
  )
)

(define-public (vote-on-claim (claim-id uint) (vote-for bool))
  (let (
    (claim (unwrap! (map-get? claims claim-id) ERR-NOT-FOUND))
    (voter-contribution (unwrap! (map-get? pool-contributions tx-sender) ERR-NO-POOL-SHARE))
    (voting-power (get amount voter-contribution))
  )
    (asserts! (< burn-block-height (get voting-end-height claim)) ERR-VOTING-ENDED)
    (asserts! (is-none (map-get? claim-votes { claim-id: claim-id, voter: tx-sender })) 
      ERR-ALREADY-VOTED)
    (asserts! (> voting-power u0) ERR-NO-POOL-SHARE)
    
    ;; Record vote
    (map-set claim-votes
      { claim-id: claim-id, voter: tx-sender }
      { vote: vote-for, power: voting-power }
    )
    
    ;; Update claim vote counts
    (map-set claims
      claim-id
      (merge claim {
        votes-for: (if vote-for 
          (+ (get votes-for claim) voting-power)
          (get votes-for claim)
        ),
        votes-against: (if vote-for 
          (get votes-against claim)
          (+ (get votes-against claim) voting-power)
        ),
        total-voting-power: (+ (get total-voting-power claim) voting-power)
      })
    )
    
    (ok true)
  )
)

(define-public (execute-claim (claim-id uint))
  (let (
    (claim (unwrap! (map-get? claims claim-id) ERR-NOT-FOUND))
    (approval-pct (if (> (get total-voting-power claim) u0)
      (/ (* (get votes-for claim) u100) (get total-voting-power claim))
      u0
    ))
    (payout-amount (get amount claim))
  )
    (asserts! (>= burn-block-height (get voting-end-height claim)) ERR-VOTING-ACTIVE)
    (asserts! (not (get executed claim)) ERR-ALREADY-EXECUTED)
    (asserts! (>= approval-pct APPROVAL-THRESHOLD) ERR-CLAIM-NOT-APPROVED)
    (asserts! (>= (var-get total-pool-balance) payout-amount) ERR-POOL-UNDERFUNDED)
    
    ;; Execute payout
    (try! (as-contract (stx-transfer? payout-amount tx-sender (get claimant claim))))
    
    ;; Update claim status
    (map-set claims
      claim-id
      (merge claim {
        executed: true,
        approved: true
      })
    )
    
    ;; Update counters
    (var-set total-pool-balance (- (var-get total-pool-balance) payout-amount))
    (var-set total-claims-approved (+ (var-get total-claims-approved) u1))
    (var-set total-payouts (+ (var-get total-payouts) payout-amount))
    
    (ok true)
  )
)

;; Emergency functions (owner only)

(define-public (update-offset-verification (offset-id uint) (verified bool))
  (let (
    (offset (unwrap! (map-get? offset-registry offset-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set offset-registry
      offset-id
      (merge offset { verified: verified })
    )
    
    (ok true)
  )
)

(define-public (emergency-pause-offset (offset-id uint))
  (let (
    (offset (unwrap! (map-get? offset-registry offset-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    
    (map-set offset-registry
      offset-id
      (merge offset { insured: false })
    )
    
    (ok true)
  )
)

