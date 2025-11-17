(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-INSPECTION-NOT-FOUND (err u301))
(define-constant ERR-INSPECTION-EXISTS (err u302))
(define-constant ERR-INVALID-STATUS (err u303))
(define-constant ERR-ALREADY-VERIFIED (err u304))

(define-data-var inspection-id-counter uint u0)

(define-map property-inspections
  { inspection-id: uint }
  {
    property-id: uint,
    inspector: principal,
    inspection-type: uint,
    condition-hash: (buff 32),
    photos-hash: (buff 32),
    notes: (string-ascii 512),
    timestamp: uint,
    verified: bool,
    verifier: (optional principal),
    tenant-signed: bool,
    landlord-signed: bool
  }
)

(define-map authorized-inspectors
  { inspector: principal }
  { authorized: bool, credentials: (string-ascii 256), joined-at: uint }
)

(define-public (register-inspector (credentials (string-ascii 256)))
  (begin
    (map-set authorized-inspectors
      { inspector: tx-sender }
      { authorized: true, credentials: credentials, joined-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (create-inspection 
  (property-id uint) 
  (inspection-type uint) 
  (condition-hash (buff 32)) 
  (photos-hash (buff 32)) 
  (notes (string-ascii 512)))
  (let ((new-inspection-id (+ (var-get inspection-id-counter) u1)))
    (asserts! (or (is-eq inspection-type u1) (is-eq inspection-type u2)) ERR-INVALID-STATUS)
    (map-set property-inspections
      { inspection-id: new-inspection-id }
      {
        property-id: property-id,
        inspector: tx-sender,
        inspection-type: inspection-type,
        condition-hash: condition-hash,
        photos-hash: photos-hash,
        notes: notes,
        timestamp: stacks-block-height,
        verified: false,
        verifier: none,
        tenant-signed: false,
        landlord-signed: false
      }
    )
    (var-set inspection-id-counter new-inspection-id)
    (ok new-inspection-id)
  )
)

(define-public (sign-inspection (inspection-id uint) (is-landlord bool))
  (let ((inspection (unwrap! (map-get? property-inspections { inspection-id: inspection-id }) ERR-INSPECTION-NOT-FOUND)))
    (map-set property-inspections
      { inspection-id: inspection-id }
      (merge inspection {
        tenant-signed: (if is-landlord (get tenant-signed inspection) true),
        landlord-signed: (if is-landlord true (get landlord-signed inspection))
      })
    )
    (ok true)
  )
)

(define-public (verify-inspection (inspection-id uint))
  (let ((inspection (unwrap! (map-get? property-inspections { inspection-id: inspection-id }) ERR-INSPECTION-NOT-FOUND)))
    (asserts! (is-some (map-get? authorized-inspectors { inspector: tx-sender })) ERR-NOT-AUTHORIZED)
    (asserts! (not (get verified inspection)) ERR-ALREADY-VERIFIED)
    (map-set property-inspections
      { inspection-id: inspection-id }
      (merge inspection { verified: true, verifier: (some tx-sender) })
    )
    (ok true)
  )
)

(define-read-only (get-inspection (inspection-id uint))
  (map-get? property-inspections { inspection-id: inspection-id })
)

(define-read-only (get-inspector (inspector principal))
  (map-get? authorized-inspectors { inspector: inspector })
)

(define-read-only (get-inspection-counter)
  (var-get inspection-id-counter)
)
