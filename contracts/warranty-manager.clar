;; Warranty Manager Smart Contract
;; Manages automotive warranties with service history tracking and automated claim processing

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-warranty (err u103))
(define-constant err-warranty-expired (err u104))
(define-constant err-claim-denied (err u105))
(define-constant err-already-exists (err u106))
(define-constant err-invalid-mileage (err u107))
(define-constant err-unauthorized-dealer (err u108))

;; Warranty Status Constants
(define-constant status-active u1)
(define-constant status-expired u2)
(define-constant status-voided u3)
(define-constant status-transferred u4)
(define-constant status-suspended u5)

;; Warranty Type Constants
(define-constant type-comprehensive u1)
(define-constant type-powertrain u2)
(define-constant type-corrosion u3)
(define-constant type-emissions u4)
(define-constant type-extended u5)
(define-constant type-certified-preowned u6)

;; Claim Status Constants
(define-constant claim-pending u1)
(define-constant claim-approved u2)
(define-constant claim-denied u3)
(define-constant claim-completed u4)
(define-constant claim-cancelled u5)

;; Service Type Constants
(define-constant service-maintenance u1)
(define-constant service-repair u2)
(define-constant service-recall u3)
(define-constant service-diagnostic u4)
(define-constant service-warranty u5)

;; Data Variables
(define-data-var next-warranty-id uint u1)
(define-data-var next-claim-id uint u1)
(define-data-var next-service-id uint u1)
(define-data-var total-warranties uint u0)
(define-data-var total-claims uint u0)
(define-data-var total-services uint u0)
(define-data-var total-claim-amount uint u0)

;; Data Maps
;; Vehicle warranty information
(define-map vehicle-warranties
  { warranty-id: uint }
  {
    vehicle-vin: (string-ascii 17),
    owner: principal,
    manufacturer: principal,
    dealer: principal,
    vehicle-year: uint,
    make: (string-ascii 50),
    model: (string-ascii 100),
    trim: (string-ascii 50),
    engine-type: (string-ascii 50),
    transmission-type: (string-ascii 50),
    warranty-type: uint,
    start-date: uint,
    end-date: uint,
    mileage-limit: uint,
    current-mileage: uint,
    status: uint,
    coverage-amount: uint,
    deductible: uint,
    transferable: bool,
    last-updated: uint
  }
)

;; VIN to warranty ID mapping
(define-map vin-to-warranty
  { vin: (string-ascii 17) }
  { warranty-id: uint }
)

;; Owner to warranties mapping
(define-map owner-warranties
  { owner: principal, index: uint }
  { warranty-id: uint }
)

;; Owner warranty counts
(define-map owner-warranty-count
  { owner: principal }
  { count: uint }
)

;; Authorized dealers and service centers
(define-map authorized-dealers
  { dealer: principal }
  {
    dealer-name: (string-ascii 100),
    license-number: (string-ascii 50),
    address: (string-ascii 300),
    phone: (string-ascii 20),
    manufacturer: principal,
    service-types: (list 10 uint),
    certification-level: uint,
    customer-rating: uint,
    registration-date: uint,
    active: bool,
    warranties-serviced: uint
  }
)

;; Warranty claims
(define-map warranty-claims
  { claim-id: uint }
  {
    warranty-id: uint,
    claimant: principal,
    dealer: principal,
    service-advisor: (string-ascii 100),
    claim-date: uint,
    service-date: uint,
    mileage-at-service: uint,
    problem-description: (string-ascii 500),
    parts-replaced: (list 10 (string-ascii 100)),
    labor-hours: uint,
    parts-cost: uint,
    labor-cost: uint,
    total-cost: uint,
    claim-status: uint,
    approval-date: (optional uint),
    denial-reason: (optional (string-ascii 200)),
    completion-date: (optional uint),
    customer-satisfaction: (optional uint)
  }
)

;; Service history records
(define-map service-records
  { service-id: uint }
  {
    warranty-id: uint,
    vehicle-vin: (string-ascii 17),
    service-provider: principal,
    service-type: uint,
    service-date: uint,
    mileage: uint,
    services-performed: (list 20 (string-ascii 100)),
    parts-used: (list 15 (string-ascii 100)),
    technician: (string-ascii 100),
    labor-hours: uint,
    cost: uint,
    warranty-work: bool,
    next-service-due: (optional uint),
    next-service-mileage: (optional uint),
    notes: (string-ascii 500)
  }
)

;; Warranty coverage definitions
(define-map coverage-definitions
  { warranty-type: uint }
  {
    coverage-name: (string-ascii 100),
    duration-months: uint,
    mileage-limit: uint,
    covered-components: (list 50 (string-ascii 100)),
    exclusions: (list 20 (string-ascii 100)),
    deductible-amount: uint,
    max-claim-amount: uint,
    transferable: bool,
    description: (string-ascii 500)
  }
)

;; Manufacturer information
(define-map manufacturers
  { manufacturer: principal }
  {
    company-name: (string-ascii 100),
    headquarters: (string-ascii 200),
    contact-info: (string-ascii 200),
    warranty-hotline: (string-ascii 20),
    website: (string-ascii 100),
    established-date: uint,
    active: bool,
    total-warranties-issued: uint,
    total-claims-processed: uint
  }
)

;; Recall and technical service bulletins
(define-map recalls-tsbs
  { recall-id: uint }
  {
    manufacturer: principal,
    recall-number: (string-ascii 50),
    affected-vins: (list 1000 (string-ascii 17)),
    issue-description: (string-ascii 500),
    remedy-description: (string-ascii 500),
    recall-date: uint,
    completion-deadline: (optional uint),
    safety-related: bool,
    tsb-number: (optional (string-ascii 50)),
    estimated-repair-time: uint
  }
)

(define-data-var next-recall-id uint u1)

;; Private Functions

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

;; Check if dealer is authorized
(define-private (is-authorized-dealer (dealer principal))
  (match (map-get? authorized-dealers { dealer: dealer })
    dealer-info (get active dealer-info)
    false
  )
)

;; Get current timestamp
(define-private (get-current-time)
  stacks-block-height
)

;; Validate VIN format (basic check)
(define-private (validate-vin (vin (string-ascii 17)))
  (is-eq (len vin) u17)
)

;; Check if warranty is active and valid
(define-private (is-warranty-valid (warranty-info (tuple (vehicle-vin (string-ascii 17)) (owner principal) (manufacturer principal) (dealer principal) (vehicle-year uint) (make (string-ascii 50)) (model (string-ascii 100)) (trim (string-ascii 50)) (engine-type (string-ascii 50)) (transmission-type (string-ascii 50)) (warranty-type uint) (start-date uint) (end-date uint) (mileage-limit uint) (current-mileage uint) (status uint) (coverage-amount uint) (deductible uint) (transferable bool) (last-updated uint))) (current-mileage uint))
  (and
    (is-eq (get status warranty-info) status-active)
    (> (get end-date warranty-info) (get-current-time))
    (<= current-mileage (get mileage-limit warranty-info))
  )
)

;; Calculate warranty expiration based on time and mileage
(define-private (calculate-warranty-end-date (start-date uint) (duration-months uint))
  (+ start-date (* duration-months u4380)) ;; Approximate blocks per month
)

;; Validate claim amount
(define-private (validate-claim-amount (parts-cost uint) (labor-cost uint) (max-coverage uint))
  (<= (+ parts-cost labor-cost) max-coverage)
)

;; Public Functions

;; Register manufacturer
(define-public (register-manufacturer
                 (manufacturer principal)
                 (company-name (string-ascii 100))
                 (headquarters (string-ascii 200))
                 (contact-info (string-ascii 200))
                 (warranty-hotline (string-ascii 20))
                 (website (string-ascii 100)))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (map-set manufacturers
      { manufacturer: manufacturer }
      {
        company-name: company-name,
        headquarters: headquarters,
        contact-info: contact-info,
        warranty-hotline: warranty-hotline,
        website: website,
        established-date: (get-current-time),
        active: true,
        total-warranties-issued: u0,
        total-claims-processed: u0
      }
    )
    (ok true)
  )
)

;; Register authorized dealer
(define-public (register-dealer
                 (dealer principal)
                 (dealer-name (string-ascii 100))
                 (license-number (string-ascii 50))
                 (address (string-ascii 300))
                 (phone (string-ascii 20))
                 (manufacturer principal)
                 (service-types (list 10 uint))
                 (certification-level uint))
  (begin
    (asserts! (or (is-contract-owner) (is-eq tx-sender manufacturer)) err-unauthorized)
    (map-set authorized-dealers
      { dealer: dealer }
      {
        dealer-name: dealer-name,
        license-number: license-number,
        address: address,
        phone: phone,
        manufacturer: manufacturer,
        service-types: service-types,
        certification-level: certification-level,
        customer-rating: u5,
        registration-date: (get-current-time),
        active: true,
        warranties-serviced: u0
      }
    )
    (ok true)
  )
)

;; Define warranty coverage
(define-public (define-warranty-coverage
                 (warranty-type uint)
                 (coverage-name (string-ascii 100))
                 (duration-months uint)
                 (mileage-limit uint)
                 (covered-components (list 50 (string-ascii 100)))
                 (exclusions (list 20 (string-ascii 100)))
                 (deductible-amount uint)
                 (max-claim-amount uint)
                 (transferable bool)
                 (description (string-ascii 500)))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (map-set coverage-definitions
      { warranty-type: warranty-type }
      {
        coverage-name: coverage-name,
        duration-months: duration-months,
        mileage-limit: mileage-limit,
        covered-components: covered-components,
        exclusions: exclusions,
        deductible-amount: deductible-amount,
        max-claim-amount: max-claim-amount,
        transferable: transferable,
        description: description
      }
    )
    (ok true)
  )
)

;; Register vehicle warranty
(define-public (register-warranty
                 (vehicle-vin (string-ascii 17))
                 (owner principal)
                 (dealer principal)
                 (vehicle-year uint)
                 (make (string-ascii 50))
                 (model (string-ascii 100))
                 (trim (string-ascii 50))
                 (engine-type (string-ascii 50))
                 (transmission-type (string-ascii 50))
                 (warranty-type uint)
                 (current-mileage uint)
                 (coverage-amount uint))
  (let
    (
      (warranty-id (var-get next-warranty-id))
      (current-time (get-current-time))
      (coverage-info (unwrap! (map-get? coverage-definitions { warranty-type: warranty-type }) err-not-found))
      (end-date (calculate-warranty-end-date current-time (get duration-months coverage-info)))
      (owner-count (default-to u0 (get count (map-get? owner-warranty-count { owner: owner }))))
    )
    (begin
      ;; Verify caller is authorized (manufacturer or dealer)
      (asserts! (or
        (is-authorized-dealer tx-sender)
        (is-authorized-dealer dealer)
      ) err-unauthorized)
      
      ;; Validate VIN
      (asserts! (validate-vin vehicle-vin) err-invalid-warranty)
      
      ;; Check VIN doesn't already exist
      (asserts! (is-none (map-get? vin-to-warranty { vin: vehicle-vin })) err-already-exists)
      
      ;; Create warranty record
      (map-set vehicle-warranties
        { warranty-id: warranty-id }
        {
          vehicle-vin: vehicle-vin,
          owner: owner,
          manufacturer: tx-sender,
          dealer: dealer,
          vehicle-year: vehicle-year,
          make: make,
          model: model,
          trim: trim,
          engine-type: engine-type,
          transmission-type: transmission-type,
          warranty-type: warranty-type,
          start-date: current-time,
          end-date: end-date,
          mileage-limit: (get mileage-limit coverage-info),
          current-mileage: current-mileage,
          status: status-active,
          coverage-amount: coverage-amount,
          deductible: (get deductible-amount coverage-info),
          transferable: (get transferable coverage-info),
          last-updated: current-time
        }
      )
      
      ;; Create VIN mapping
      (map-set vin-to-warranty
        { vin: vehicle-vin }
        { warranty-id: warranty-id }
      )
      
      ;; Add to owner's warranty list
      (map-set owner-warranties
        { owner: owner, index: owner-count }
        { warranty-id: warranty-id }
      )
      
      ;; Update owner warranty count
      (map-set owner-warranty-count
        { owner: owner }
        { count: (+ owner-count u1) }
      )
      
      ;; Update manufacturer statistics
      (match (map-get? manufacturers { manufacturer: tx-sender })
        mfg-info
          (map-set manufacturers
            { manufacturer: tx-sender }
            (merge mfg-info {
              total-warranties-issued: (+ (get total-warranties-issued mfg-info) u1)
            })
          )
        false
      )
      
      ;; Update counters
      (var-set next-warranty-id (+ warranty-id u1))
      (var-set total-warranties (+ (var-get total-warranties) u1))
      
      (ok warranty-id)
    )
  )
)

;; Submit warranty claim
(define-public (submit-claim
                 (warranty-id uint)
                 (dealer principal)
                 (service-advisor (string-ascii 100))
                 (service-date uint)
                 (mileage-at-service uint)
                 (problem-description (string-ascii 500))
                 (parts-replaced (list 10 (string-ascii 100)))
                 (labor-hours uint)
                 (parts-cost uint)
                 (labor-cost uint))
  (let
    (
      (claim-id (var-get next-claim-id))
      (current-time (get-current-time))
      (warranty-info (unwrap! (map-get? vehicle-warranties { warranty-id: warranty-id }) err-not-found))
      (total-cost (+ parts-cost labor-cost))
    )
    (begin
      ;; Verify caller is authorized dealer
      (asserts! (is-authorized-dealer tx-sender) err-unauthorized-dealer)
      
      ;; Verify warranty is valid
      (asserts! (is-warranty-valid warranty-info mileage-at-service) err-warranty-expired)
      
      ;; Validate claim amount
      (asserts! (validate-claim-amount parts-cost labor-cost (get coverage-amount warranty-info)) err-claim-denied)
      
      ;; Create claim record
      (map-set warranty-claims
        { claim-id: claim-id }
        {
          warranty-id: warranty-id,
          claimant: (get owner warranty-info),
          dealer: dealer,
          service-advisor: service-advisor,
          claim-date: current-time,
          service-date: service-date,
          mileage-at-service: mileage-at-service,
          problem-description: problem-description,
          parts-replaced: parts-replaced,
          labor-hours: labor-hours,
          parts-cost: parts-cost,
          labor-cost: labor-cost,
          total-cost: total-cost,
          claim-status: claim-pending,
          approval-date: none,
          denial-reason: none,
          completion-date: none,
          customer-satisfaction: none
        }
      )
      
      ;; Update warranty mileage
      (map-set vehicle-warranties
        { warranty-id: warranty-id }
        (merge warranty-info {
          current-mileage: mileage-at-service,
          last-updated: current-time
        })
      )
      
      ;; Update counters
      (var-set next-claim-id (+ claim-id u1))
      (var-set total-claims (+ (var-get total-claims) u1))
      
      (ok claim-id)
    )
  )
)

;; Process claim (approve/deny)
(define-public (process-claim
                 (claim-id uint)
                 (approved bool)
                 (denial-reason (optional (string-ascii 200))))
  (let
    (
      (claim-info (unwrap! (map-get? warranty-claims { claim-id: claim-id }) err-not-found))
      (warranty-info (unwrap! (map-get? vehicle-warranties { warranty-id: (get warranty-id claim-info) }) err-not-found))
      (current-time (get-current-time))
      (new-status (if approved claim-approved claim-denied))
    )
    (begin
      ;; Verify caller is manufacturer
      (asserts! (is-eq tx-sender (get manufacturer warranty-info)) err-unauthorized)
      
      ;; Update claim status
      (map-set warranty-claims
        { claim-id: claim-id }
        (merge claim-info {
          claim-status: new-status,
          approval-date: (some current-time),
          denial-reason: denial-reason
        })
      )
      
      ;; Update total claim amount if approved
      (if approved
        (var-set total-claim-amount (+ (var-get total-claim-amount) (get total-cost claim-info)))
        true
      )
      
      ;; Update manufacturer statistics
      (match (map-get? manufacturers { manufacturer: tx-sender })
        mfg-info
          (map-set manufacturers
            { manufacturer: tx-sender }
            (merge mfg-info {
              total-claims-processed: (+ (get total-claims-processed mfg-info) u1)
            })
          )
        false
      )
      
      (ok approved)
    )
  )
)

;; Add service record
(define-public (add-service-record
                 (warranty-id uint)
                 (service-type uint)
                 (mileage uint)
                 (services-performed (list 20 (string-ascii 100)))
                 (parts-used (list 15 (string-ascii 100)))
                 (technician (string-ascii 100))
                 (labor-hours uint)
                 (cost uint)
                 (warranty-work bool)
                 (notes (string-ascii 500)))
  (let
    (
      (service-id (var-get next-service-id))
      (current-time (get-current-time))
      (warranty-info (unwrap! (map-get? vehicle-warranties { warranty-id: warranty-id }) err-not-found))
    )
    (begin
      ;; Verify caller is authorized dealer
      (asserts! (is-authorized-dealer tx-sender) err-unauthorized-dealer)
      
      ;; Create service record
      (map-set service-records
        { service-id: service-id }
        {
          warranty-id: warranty-id,
          vehicle-vin: (get vehicle-vin warranty-info),
          service-provider: tx-sender,
          service-type: service-type,
          service-date: current-time,
          mileage: mileage,
          services-performed: services-performed,
          parts-used: parts-used,
          technician: technician,
          labor-hours: labor-hours,
          cost: cost,
          warranty-work: warranty-work,
          next-service-due: none,
          next-service-mileage: none,
          notes: notes
        }
      )
      
      ;; Update warranty mileage
      (map-set vehicle-warranties
        { warranty-id: warranty-id }
        (merge warranty-info {
          current-mileage: mileage,
          last-updated: current-time
        })
      )
      
      ;; Update dealer statistics
      (match (map-get? authorized-dealers { dealer: tx-sender })
        dealer-info
          (map-set authorized-dealers
            { dealer: tx-sender }
            (merge dealer-info {
              warranties-serviced: (+ (get warranties-serviced dealer-info) u1)
            })
          )
        false
      )
      
      ;; Update counters
      (var-set next-service-id (+ service-id u1))
      (var-set total-services (+ (var-get total-services) u1))
      
      (ok service-id)
    )
  )
)

;; Transfer warranty ownership
(define-public (transfer-warranty
                 (warranty-id uint)
                 (new-owner principal))
  (let
    (
      (warranty-info (unwrap! (map-get? vehicle-warranties { warranty-id: warranty-id }) err-not-found))
      (current-time (get-current-time))
      (old-owner (get owner warranty-info))
      (new-owner-count (default-to u0 (get count (map-get? owner-warranty-count { owner: new-owner }))))
    )
    (begin
      ;; Verify caller is current owner
      (asserts! (is-eq tx-sender old-owner) err-unauthorized)
      
      ;; Verify warranty is transferable
      (asserts! (get transferable warranty-info) err-invalid-warranty)
      
      ;; Update warranty ownership
      (map-set vehicle-warranties
        { warranty-id: warranty-id }
        (merge warranty-info {
          owner: new-owner,
          status: status-transferred,
          last-updated: current-time
        })
      )
      
      ;; Add to new owner's warranty list
      (map-set owner-warranties
        { owner: new-owner, index: new-owner-count }
        { warranty-id: warranty-id }
      )
      
      ;; Update new owner warranty count
      (map-set owner-warranty-count
        { owner: new-owner }
        { count: (+ new-owner-count u1) }
      )
      
      (ok true)
    )
  )
)

;; Read-only functions

;; Get warranty information
(define-read-only (get-warranty (warranty-id uint))
  (map-get? vehicle-warranties { warranty-id: warranty-id })
)

;; Get warranty by VIN
(define-read-only (get-warranty-by-vin (vin (string-ascii 17)))
  (match (map-get? vin-to-warranty { vin: vin })
    vin-mapping
      (let
        (
          (warranty-id (get warranty-id vin-mapping))
        )
        (map-get? vehicle-warranties { warranty-id: warranty-id })
      )
    none
  )
)

;; Get claim information
(define-read-only (get-claim (claim-id uint))
  (map-get? warranty-claims { claim-id: claim-id })
)

;; Get service record
(define-read-only (get-service-record (service-id uint))
  (map-get? service-records { service-id: service-id })
)

;; Get dealer information
(define-read-only (get-dealer-info (dealer principal))
  (map-get? authorized-dealers { dealer: dealer })
)

;; Get manufacturer information
(define-read-only (get-manufacturer-info (manufacturer principal))
  (map-get? manufacturers { manufacturer: manufacturer })
)

;; Get warranty coverage definition
(define-read-only (get-coverage-definition (warranty-type uint))
  (map-get? coverage-definitions { warranty-type: warranty-type })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-warranties: (var-get total-warranties),
    total-claims: (var-get total-claims),
    total-services: (var-get total-services),
    total-claim-amount: (var-get total-claim-amount)
  }
)

;; Check if dealer is authorized
(define-read-only (is-dealer-authorized (dealer principal))
  (is-authorized-dealer dealer)
)

;; Get owner warranty count
(define-read-only (get-owner-warranty-count (owner principal))
  (default-to u0 (get count (map-get? owner-warranty-count { owner: owner })))
)

;; Verify warranty validity
(define-read-only (verify-warranty-status (warranty-id uint) (current-mileage uint))
  (match (map-get? vehicle-warranties { warranty-id: warranty-id })
    warranty-info
      {
        valid: (is-warranty-valid warranty-info current-mileage),
        status: (get status warranty-info),
        expires-at: (get end-date warranty-info),
        mileage-limit: (get mileage-limit warranty-info)
      }
    { valid: false, status: u0, expires-at: u0, mileage-limit: u0 }
  )
)
