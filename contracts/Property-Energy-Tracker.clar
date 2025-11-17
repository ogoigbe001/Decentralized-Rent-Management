(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-READING (err u401))
(define-constant ERR-INSUFFICIENT-POOL (err u402))
(define-constant ERR-ALREADY-SUBMITTED (err u403))
(define-constant ERR-NO-BASELINE (err u404))

(define-data-var energy-report-counter uint u0)
(define-data-var sustainability-pool uint u0)
(define-data-var reward-multiplier uint u100)

(define-map energy-reports
  { property-id: uint, report-id: uint }
  {
    tenant: principal,
    electricity-kwh: uint,
    water-gallons: uint,
    gas-therms: uint,
    month-year: uint,
    submitted-at: uint,
    verified: bool
  }
)

(define-map property-green-scores
  { property-id: uint }
  {
    total-reports: uint,
    average-electricity: uint,
    average-water: uint,
    average-gas: uint,
    green-score: uint,
    total-rewards: uint,
    last-report-month: uint
  }
)

(define-map tenant-rewards
  { tenant: principal }
  { total-earned: uint, last-claim: uint }
)

(define-public (fund-sustainability-pool (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set sustainability-pool (+ (var-get sustainability-pool) amount))
    (ok true)
  )
)

(define-public (submit-energy-report 
  (property-id uint) 
  (electricity-kwh uint) 
  (water-gallons uint) 
  (gas-therms uint) 
  (month-year uint))
  (let (
    (new-report-id (+ (var-get energy-report-counter) u1))
    (current-score (default-to 
      { total-reports: u0, average-electricity: u0, average-water: u0, average-gas: u0, 
        green-score: u50, total-rewards: u0, last-report-month: u0 }
      (map-get? property-green-scores { property-id: property-id })))
  )
    (asserts! (not (is-eq (get last-report-month current-score) month-year)) ERR-ALREADY-SUBMITTED)
    (map-set energy-reports
      { property-id: property-id, report-id: new-report-id }
      {
        tenant: tx-sender,
        electricity-kwh: electricity-kwh,
        water-gallons: water-gallons,
        gas-therms: gas-therms,
        month-year: month-year,
        submitted-at: stacks-block-height,
        verified: false
      }
    )
    (var-set energy-report-counter new-report-id)
    (update-green-score property-id electricity-kwh water-gallons gas-therms month-year)
    (ok new-report-id)
  )
)

(define-private (update-green-score 
  (property-id uint) 
  (electricity uint) 
  (water uint) 
  (gas uint) 
  (month uint))
  (let (
    (current (default-to 
      { total-reports: u0, average-electricity: u0, average-water: u0, average-gas: u0, 
        green-score: u50, total-rewards: u0, last-report-month: u0 }
      (map-get? property-green-scores { property-id: property-id })))
    (new-total (+ (get total-reports current) u1))
    (new-avg-elec (/ (+ (* (get average-electricity current) (get total-reports current)) electricity) new-total))
    (new-avg-water (/ (+ (* (get average-water current) (get total-reports current)) water) new-total))
    (new-avg-gas (/ (+ (* (get average-gas current) (get total-reports current)) gas) new-total))
    (score (calculate-green-score new-avg-elec new-avg-water new-avg-gas))
  )
    (map-set property-green-scores
      { property-id: property-id }
      {
        total-reports: new-total,
        average-electricity: new-avg-elec,
        average-water: new-avg-water,
        average-gas: new-avg-gas,
        green-score: score,
        total-rewards: (get total-rewards current),
        last-report-month: month
      }
    )
    true
  )
)

(define-private (calculate-green-score (elec uint) (water uint) (gas uint))
  (let (
    (elec-score (if (<= elec u500) u100 (if (<= elec u800) u70 u40)))
    (water-score (if (<= water u3000) u100 (if (<= water u5000) u70 u40)))
    (gas-score (if (<= gas u30) u100 (if (<= gas u50) u70 u40)))
  )
    (/ (+ (+ elec-score water-score) gas-score) u3)
  )
)

(define-public (claim-efficiency-reward (property-id uint))
  (let (
    (score-data (unwrap! (map-get? property-green-scores { property-id: property-id }) ERR-NO-BASELINE))
    (reward-amount (* (get green-score score-data) (var-get reward-multiplier)))
  )
    (asserts! (>= (get green-score score-data) u70) ERR-INVALID-READING)
    (asserts! (>= (var-get sustainability-pool) reward-amount) ERR-INSUFFICIENT-POOL)
    (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
    (var-set sustainability-pool (- (var-get sustainability-pool) reward-amount))
    (map-set property-green-scores
      { property-id: property-id }
      (merge score-data { total-rewards: (+ (get total-rewards score-data) reward-amount) })
    )
    (ok reward-amount)
  )
)

(define-read-only (get-energy-report (property-id uint) (report-id uint))
  (map-get? energy-reports { property-id: property-id, report-id: report-id })
)

(define-read-only (get-green-score (property-id uint))
  (map-get? property-green-scores { property-id: property-id })
)

(define-read-only (get-pool-balance)
  (var-get sustainability-pool)
)
