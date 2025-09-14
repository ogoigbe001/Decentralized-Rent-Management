(define-constant ERR-NOT-POOL-MEMBER (err u200))
(define-constant ERR-INSUFFICIENT-POOL-FUNDS (err u201))
(define-constant ERR-CLAIM-NOT-FOUND (err u202))
(define-constant ERR-CLAIM-ALREADY-PROCESSED (err u203))
(define-constant ERR-INVALID-CLAIM-AMOUNT (err u204))
(define-constant ERR-NOT-ENOUGH-VOTES (err u205))

(define-data-var insurance-claim-counter uint u0)
(define-data-var total-pool-balance uint u0)

(define-map insurance-members
  { landlord: principal }
  {
    monthly-contribution: uint,
    total-contributed: uint,
    properties-covered: uint,
    joined-at: uint,
    active: bool
  }
)

(define-map insurance-claims
  { claim-id: uint }
  {
    landlord: principal,
    property-id: uint,
    claim-type: uint,
    amount: uint,
    description: (string-ascii 256),
    submitted-at: uint,
    processed: bool,
    approved: bool,
    votes-for: uint,
    votes-against: uint,
    total-voters: uint
  }
)

(define-map claim-votes
  { claim-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

(define-public (join-insurance-pool (monthly-contribution uint) (properties-covered uint))
  (begin
    (asserts! (> monthly-contribution u0) ERR-INVALID-CLAIM-AMOUNT)
    (asserts! (> properties-covered u0) ERR-INVALID-CLAIM-AMOUNT)
    (try! (stx-transfer? (* monthly-contribution u12) tx-sender (as-contract tx-sender)))
    (map-set insurance-members
      { landlord: tx-sender }
      {
        monthly-contribution: monthly-contribution,
        total-contributed: (* monthly-contribution u12),
        properties-covered: properties-covered,
        joined-at: stacks-block-height,
        active: true
      }
    )
    (var-set total-pool-balance (+ (var-get total-pool-balance) (* monthly-contribution u12)))
    (ok true)
  )
)

(define-public (submit-insurance-claim (property-id uint) (claim-type uint) (amount uint) (description (string-ascii 256)))
  (let (
    (member (unwrap! (map-get? insurance-members { landlord: tx-sender }) ERR-NOT-POOL-MEMBER))
    (new-claim-id (+ (var-get insurance-claim-counter) u1))
  )
    (asserts! (get active member) ERR-NOT-POOL-MEMBER)
    (asserts! (> amount u0) ERR-INVALID-CLAIM-AMOUNT)
    (asserts! (<= amount (/ (var-get total-pool-balance) u2)) ERR-INVALID-CLAIM-AMOUNT)
    (asserts! (and (>= claim-type u1) (<= claim-type u3)) ERR-INVALID-CLAIM-AMOUNT)
    (map-set insurance-claims
      { claim-id: new-claim-id }
      {
        landlord: tx-sender,
        property-id: property-id,
        claim-type: claim-type,
        amount: amount,
        description: description,
        submitted-at: stacks-block-height,
        processed: false,
        approved: false,
        votes-for: u0,
        votes-against: u0,
        total-voters: u0
      }
    )
    (var-set insurance-claim-counter new-claim-id)
    (ok new-claim-id)
  )
)

(define-public (vote-on-claim (claim-id uint) (vote-for bool))
  (let (
    (claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND))
    (member (unwrap! (map-get? insurance-members { landlord: tx-sender }) ERR-NOT-POOL-MEMBER))
  )
    (asserts! (get active member) ERR-NOT-POOL-MEMBER)
    (asserts! (not (get processed claim)) ERR-CLAIM-ALREADY-PROCESSED)
    (asserts! (is-none (map-get? claim-votes { claim-id: claim-id, voter: tx-sender })) ERR-CLAIM-ALREADY-PROCESSED)
    (map-set claim-votes
      { claim-id: claim-id, voter: tx-sender }
      { vote: vote-for, voted-at: stacks-block-height }
    )
    (map-set insurance-claims
      { claim-id: claim-id }
      (merge claim {
        votes-for: (if vote-for (+ (get votes-for claim) u1) (get votes-for claim)),
        votes-against: (if vote-for (get votes-against claim) (+ (get votes-against claim) u1)),
        total-voters: (+ (get total-voters claim) u1)
      })
    )
    (ok true)
  )
)

(define-public (process-claim (claim-id uint))
  (let ((claim (unwrap! (map-get? insurance-claims { claim-id: claim-id }) ERR-CLAIM-NOT-FOUND)))
    (asserts! (not (get processed claim)) ERR-CLAIM-ALREADY-PROCESSED)
    (asserts! (>= (get total-voters claim) u3) ERR-NOT-ENOUGH-VOTES)
    (let ((approved (> (get votes-for claim) (get votes-against claim))))
      (if approved
        (begin
          (asserts! (>= (var-get total-pool-balance) (get amount claim)) ERR-INSUFFICIENT-POOL-FUNDS)
          (try! (as-contract (stx-transfer? (get amount claim) tx-sender (get landlord claim))))
          (var-set total-pool-balance (- (var-get total-pool-balance) (get amount claim)))
        )
        true
      )
      (map-set insurance-claims
        { claim-id: claim-id }
        (merge claim { processed: true, approved: approved })
      )
      (ok approved)
    )
  )
)

(define-read-only (get-pool-balance)
  (var-get total-pool-balance)
)

(define-read-only (get-insurance-member (landlord principal))
  (map-get? insurance-members { landlord: landlord })
)

(define-read-only (get-insurance-claim (claim-id uint))
  (map-get? insurance-claims { claim-id: claim-id })
)

(define-read-only (get-claim-counter)
  (var-get insurance-claim-counter)
)
