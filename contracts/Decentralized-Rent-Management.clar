(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPERTY-NOT-FOUND (err u101))
(define-constant ERR-RENTAL-NOT-FOUND (err u102))
(define-constant ERR-PAYMENT-FAILED (err u103))
(define-constant ERR-DISPUTE-NOT-FOUND (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-DISPUTE-RESOLVED (err u106))
(define-constant ERR-INSUFFICIENT-FUNDS (err u107))
(define-constant ERR-RENTAL-EXISTS (err u108))
(define-constant ERR-INVALID-AMOUNT (err u109))

(define-constant ERR-INVALID-RATING (err u110))
(define-constant ERR-RENTAL-STILL-ACTIVE (err u111))
(define-constant ERR-ALREADY-RATED (err u112))

(define-data-var property-id-counter uint u0)
(define-data-var payment-id-counter uint u0)
(define-data-var dispute-id-counter uint u0)

(define-constant ERR-MAINTENANCE-NOT-FOUND (err u113))
(define-constant ERR-MAINTENANCE-ALREADY-RESOLVED (err u114))
(define-constant ERR-INVALID-PRIORITY (err u115))

(define-data-var maintenance-id-counter uint u0)

(define-map properties
  { property-id: uint }
  {
    landlord: principal,
    address: (string-ascii 256),
    monthly-rent: uint,
    deposit: uint,
    created-at: uint
  }
)

(define-map rental-agreements
  { property-id: uint }
  {
    tenant: principal,
    landlord: principal,
    start-date: uint,
    end-date: uint,
    monthly-rent: uint,
    deposit-paid: uint,
    last-payment-date: uint,
    active: bool
  }
)

(define-map rent-payments
  { property-id: uint, payment-id: uint }
  {
    tenant: principal,
    amount: uint,
    payment-date: uint,
    late-fee: uint,
    receipt-hash: (buff 32)
  }
)

(define-map disputes
  { dispute-id: uint }
  {
    property-id: uint,
    reporter: principal,
    defendant: principal,
    description: (string-ascii 512),
    created-at: uint,
    resolved: bool,
    resolution: (string-ascii 256),
    votes-for: uint,
    votes-against: uint,
    total-voters: uint
  }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  { vote: bool, voted-at: uint }
)

(define-map dao-members
  { member: principal }
  { voting-power: uint, joined-at: uint }
)

(define-public (register-property (address (string-ascii 256)) (monthly-rent uint) (deposit uint))
  (let ((new-property-id (+ (var-get property-id-counter) u1)))
    (asserts! (> monthly-rent u0) ERR-INVALID-AMOUNT)
    (asserts! (> deposit u0) ERR-INVALID-AMOUNT)
    (map-set properties
      { property-id: new-property-id }
      {
        landlord: tx-sender,
        address: address,
        monthly-rent: monthly-rent,
        deposit: deposit,
        created-at: stacks-block-height
      }
    )
    (var-set property-id-counter new-property-id)
    (ok new-property-id)
  )
)

(define-public (create-rental-agreement (property-id uint) (tenant principal) (start-date uint) (end-date uint))
  (let ((property (unwrap! (map-get? properties { property-id: property-id }) ERR-PROPERTY-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get landlord property)) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? rental-agreements { property-id: property-id })) ERR-RENTAL-EXISTS)
    (asserts! (> end-date start-date) ERR-INVALID-AMOUNT)
    (map-set rental-agreements
      { property-id: property-id }
      {
        tenant: tenant,
        landlord: tx-sender,
        start-date: start-date,
        end-date: end-date,
        monthly-rent: (get monthly-rent property),
        deposit-paid: u0,
        last-payment-date: u0,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (pay-deposit (property-id uint))
  (let (
    (property (unwrap! (map-get? properties { property-id: property-id }) ERR-PROPERTY-NOT-FOUND))
    (rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get tenant rental)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get deposit-paid rental) u0) ERR-PAYMENT-FAILED)
    (try! (stx-transfer? (get deposit property) tx-sender (get landlord rental)))
    (map-set rental-agreements
      { property-id: property-id }
      (merge rental { deposit-paid: (get deposit property) })
    )
    (ok true)
  )
)

(define-public (pay-rent (property-id uint))
  (let (
    (rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND))
    (new-payment-id (+ (var-get payment-id-counter) u1))
    (current-block stacks-block-height)
    (days-late (calculate-days-late property-id current-block))
    (late-fee (calculate-late-fee (get monthly-rent rental) days-late))
    (total-amount (+ (get monthly-rent rental) late-fee))
    (receipt-hash (sha256 (unwrap! (to-consensus-buff? { property-id: property-id, block: current-block, tenant: tx-sender }) ERR-PAYMENT-FAILED)))
  )
    (asserts! (is-eq tx-sender (get tenant rental)) ERR-NOT-AUTHORIZED)
    (asserts! (get active rental) ERR-RENTAL-NOT-FOUND)
    (try! (stx-transfer? total-amount tx-sender (get landlord rental)))
    (map-set rent-payments
      { property-id: property-id, payment-id: new-payment-id }
      {
        tenant: tx-sender,
        amount: (get monthly-rent rental),
        payment-date: current-block,
        late-fee: late-fee,
        receipt-hash: receipt-hash
      }
    )
    (map-set rental-agreements
      { property-id: property-id }
      (merge rental { last-payment-date: current-block })
    )
    (var-set payment-id-counter new-payment-id)
    (ok { payment-id: new-payment-id, receipt-hash: receipt-hash, late-fee: late-fee })
  )
)

(define-public (report-dispute (property-id uint) (defendant principal) (description (string-ascii 512)))
  (let (
    (rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND))
    (new-dispute-id (+ (var-get dispute-id-counter) u1))
  )
    (asserts! (or (is-eq tx-sender (get tenant rental)) (is-eq tx-sender (get landlord rental))) ERR-NOT-AUTHORIZED)
    (map-set disputes
      { dispute-id: new-dispute-id }
      {
        property-id: property-id,
        reporter: tx-sender,
        defendant: defendant,
        description: description,
        created-at: stacks-block-height,
        resolved: false,
        resolution: "",
        votes-for: u0,
        votes-against: u0,
        total-voters: u0
      }
    )
    (var-set dispute-id-counter new-dispute-id)
    (ok new-dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (vote-for bool))
  (let (
    (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND))
    (dao-member (unwrap! (map-get? dao-members { member: tx-sender }) ERR-NOT-AUTHORIZED))
  )
    (asserts! (not (get resolved dispute)) ERR-DISPUTE-RESOLVED)
    (asserts! (is-none (map-get? dispute-votes { dispute-id: dispute-id, voter: tx-sender })) ERR-ALREADY-VOTED)
    (map-set dispute-votes
      { dispute-id: dispute-id, voter: tx-sender }
      { vote: vote-for, voted-at: stacks-block-height }
    )
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute {
        votes-for: (if vote-for (+ (get votes-for dispute) (get voting-power dao-member)) (get votes-for dispute)),
        votes-against: (if vote-for (get votes-against dispute) (+ (get votes-against dispute) (get voting-power dao-member))),
        total-voters: (+ (get total-voters dispute) u1)
      })
    )
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint) (resolution (string-ascii 256)))
  (let ((dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR-DISPUTE-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved dispute)) ERR-DISPUTE-RESOLVED)
    (asserts! (>= (get total-voters dispute) u3) ERR-NOT-AUTHORIZED)
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute { resolved: true, resolution: resolution })
    )
    (ok true)
  )
)

(define-public (join-dao (voting-power uint))
  (begin
    (asserts! (> voting-power u0) ERR-INVALID-AMOUNT)
    (try! (stx-transfer? (* voting-power u1000000) tx-sender CONTRACT-OWNER))
    (map-set dao-members
      { member: tx-sender }
      { voting-power: voting-power, joined-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (terminate-rental (property-id uint))
  (let ((rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get landlord rental)) ERR-NOT-AUTHORIZED)
    (map-set rental-agreements
      { property-id: property-id }
      (merge rental { active: false })
    )
    (ok true)
  )
)

(define-private (calculate-days-late (property-id uint) (current-block uint))
  (let ((rental (unwrap! (map-get? rental-agreements { property-id: property-id }) u0)))
    (if (is-eq (get last-payment-date rental) u0)
      u0
      (let ((expected-next-payment (+ (get last-payment-date rental) u144)))
        (if (> current-block expected-next-payment)
          (/ (- current-block expected-next-payment) u144)
          u0
        )
      )
    )
  )
)

(define-private (calculate-late-fee (monthly-rent uint) (days-late uint))
  (if (> days-late u0)
    (+ (* monthly-rent u5 u100) (* days-late u10000))
    u0
  )
)

(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

(define-read-only (get-rental-agreement (property-id uint))
  (map-get? rental-agreements { property-id: property-id })
)

(define-read-only (get-payment (property-id uint) (payment-id uint))
  (map-get? rent-payments { property-id: property-id, payment-id: payment-id })
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-dao-member (member principal))
  (map-get? dao-members { member: member })
)

(define-read-only (get-property-counter)
  (var-get property-id-counter)
)

(define-read-only (get-payment-counter)
  (var-get payment-id-counter)
)

(define-read-only (get-dispute-counter)
  (var-get dispute-id-counter)
)


(define-map property-ratings
  { property-id: uint, tenant: principal }
  {
    rating: uint,
    review: (string-ascii 512),
    created-at: uint
  }
)

(define-map property-rating-summary
  { property-id: uint }
  {
    total-ratings: uint,
    average-rating: uint,
    total-score: uint
  }
)

(define-public (rate-property (property-id uint) (rating uint) (review (string-ascii 512)))
  (let (
    (rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND))
    (current-summary (default-to { total-ratings: u0, average-rating: u0, total-score: u0 } 
                     (map-get? property-rating-summary { property-id: property-id })))
  )
    (asserts! (is-eq tx-sender (get tenant rental)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get active rental)) ERR-RENTAL-STILL-ACTIVE)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-RATING)
    (asserts! (is-none (map-get? property-ratings { property-id: property-id, tenant: tx-sender })) ERR-ALREADY-RATED)
    (map-set property-ratings
      { property-id: property-id, tenant: tx-sender }
      { rating: rating, review: review, created-at: stacks-block-height }
    )
    (let (
      (new-total-ratings (+ (get total-ratings current-summary) u1))
      (new-total-score (+ (get total-score current-summary) rating))
      (new-average (/ new-total-score new-total-ratings))
    )
      (map-set property-rating-summary
        { property-id: property-id }
        { total-ratings: new-total-ratings, average-rating: new-average, total-score: new-total-score }
      )
    )
    (ok true)
  )
)

(define-read-only (get-property-rating (property-id uint) (tenant principal))
  (map-get? property-ratings { property-id: property-id, tenant: tenant })
)

(define-read-only (get-property-rating-summary (property-id uint))
  (map-get? property-rating-summary { property-id: property-id })
)



(define-map maintenance-requests
  { maintenance-id: uint }
  {
    property-id: uint,
    tenant: principal,
    landlord: principal,
    description: (string-ascii 512),
    priority: uint,
    escrow-amount: uint,
    created-at: uint,
    accepted-at: uint,
    completed-at: uint,
    status: uint
  }
)

(define-map maintenance-escrow
  { maintenance-id: uint }
  { amount: uint, locked: bool }
)

(define-public (submit-maintenance-request (property-id uint) (description (string-ascii 512)) (priority uint))
  (let (
    (rental (unwrap! (map-get? rental-agreements { property-id: property-id }) ERR-RENTAL-NOT-FOUND))
    (new-maintenance-id (+ (var-get maintenance-id-counter) u1))
    (escrow-amount (if (is-eq priority u3) (get monthly-rent rental) (/ (get monthly-rent rental) u2)))
  )
    (asserts! (is-eq tx-sender (get tenant rental)) ERR-NOT-AUTHORIZED)
    (asserts! (get active rental) ERR-RENTAL-NOT-FOUND)
    (asserts! (and (>= priority u1) (<= priority u3)) ERR-INVALID-PRIORITY)
    (try! (stx-transfer? escrow-amount tx-sender (as-contract tx-sender)))
    (map-set maintenance-requests
      { maintenance-id: new-maintenance-id }
      {
        property-id: property-id,
        tenant: tx-sender,
        landlord: (get landlord rental),
        description: description,
        priority: priority,
        escrow-amount: escrow-amount,
        created-at: stacks-block-height,
        accepted-at: u0,
        completed-at: u0,
        status: u1
      }
    )
    (map-set maintenance-escrow
      { maintenance-id: new-maintenance-id }
      { amount: escrow-amount, locked: true }
    )
    (var-set maintenance-id-counter new-maintenance-id)
    (ok new-maintenance-id)
  )
)

(define-public (accept-maintenance-request (maintenance-id uint))
  (let ((request (unwrap! (map-get? maintenance-requests { maintenance-id: maintenance-id }) ERR-MAINTENANCE-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get landlord request)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status request) u1) ERR-MAINTENANCE-ALREADY-RESOLVED)
    (map-set maintenance-requests
      { maintenance-id: maintenance-id }
      (merge request { accepted-at: stacks-block-height, status: u2 })
    )
    (ok true)
  )
)

(define-public (complete-maintenance-request (maintenance-id uint))
  (let (
    (request (unwrap! (map-get? maintenance-requests { maintenance-id: maintenance-id }) ERR-MAINTENANCE-NOT-FOUND))
    (escrow (unwrap! (map-get? maintenance-escrow { maintenance-id: maintenance-id }) ERR-MAINTENANCE-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get tenant request)) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status request) u2) ERR-MAINTENANCE-ALREADY-RESOLVED)
    (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get landlord request))))
    (map-set maintenance-requests
      { maintenance-id: maintenance-id }
      (merge request { completed-at: stacks-block-height, status: u3 })
    )
    (map-set maintenance-escrow
      { maintenance-id: maintenance-id }
      (merge escrow { locked: false })
    )
    (ok true)
  )
)

(define-read-only (get-maintenance-request (maintenance-id uint))
  (map-get? maintenance-requests { maintenance-id: maintenance-id })
)

(define-read-only (get-maintenance-counter)
  (var-get maintenance-id-counter)
)