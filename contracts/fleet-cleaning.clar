(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-SCHEDULE (err u101))
(define-constant ERR-INVALID-SERVICE (err u102))
(define-constant ERR-SERVICE-NOT-FOUND (err u103))

(define-data-var next-service-id uint u0)
(define-data-var next-schedule-id uint u0)

(define-map services
  { service-id: uint }
  {
    owner: principal,
    vehicle-type: (string-ascii 50),
    location: (string-ascii 100),
    water-reclamation: bool,
    quality-score: uint,
    active: bool,
    timestamp: uint
  }
)

(define-map schedules
  { schedule-id: uint }
  {
    service-id: uint,
    scheduled-time: uint,
    status: (string-ascii 20),
    duration-minutes: uint,
    coordinator: principal
  }
)

(define-map fleet-inventory
  { fleet-id: principal }
  {
    vehicle-count: uint,
    last-service-date: uint,
    maintenance-status: (string-ascii 30)
  }
)

(define-public (register-service 
  (vehicle-type (string-ascii 50))
  (location (string-ascii 100))
  (enable-water-reclamation bool))
  (let ((service-id (var-get next-service-id)))
    (asserts! (> (len vehicle-type) u0) ERR-INVALID-SERVICE)
    (asserts! (> (len location) u0) ERR-INVALID-SERVICE)
    (map-set services
      { service-id: service-id }
      {
        owner: tx-sender,
        vehicle-type: vehicle-type,
        location: location,
        water-reclamation: enable-water-reclamation,
        quality-score: u0,
        active: true,
        timestamp: burn-block-height
      }
    )
    (var-set next-service-id (+ service-id u1))
    (ok service-id)
  )
)

(define-public (schedule-cleaning
  (service-id uint)
  (scheduled-time uint)
  (duration-minutes uint))
  (let ((schedule-id (var-get next-schedule-id)))
    (asserts! (is-some (map-get? services { service-id: service-id })) ERR-SERVICE-NOT-FOUND)
    (asserts! (> scheduled-time burn-block-height) ERR-INVALID-SCHEDULE)
    (asserts! (> duration-minutes u0) ERR-INVALID-SCHEDULE)
    (map-set schedules
      { schedule-id: schedule-id }
      {
        service-id: service-id,
        scheduled-time: scheduled-time,
        status: "pending",
        duration-minutes: duration-minutes,
        coordinator: tx-sender
      }
    )
    (var-set next-schedule-id (+ schedule-id u1))
    (ok schedule-id)
  )
)

(define-public (update-quality-score
  (service-id uint)
  (score uint))
  (let ((service (map-get? services { service-id: service-id })))
    (asserts! (is-some service) ERR-SERVICE-NOT-FOUND)
    (asserts! (<= score u100) ERR-INVALID-SERVICE)
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (let ((current-service (unwrap! service ERR-SERVICE-NOT-FOUND)))
      (map-set services
        { service-id: service-id }
        (merge current-service { quality-score: score })
      )
      (ok true)
    )
  )
)

(define-public (update-fleet-maintenance
  (vehicle-count uint)
  (maintenance-status (string-ascii 30)))
  (let ((fleet (map-get? fleet-inventory { fleet-id: tx-sender })))
    (map-set fleet-inventory
      { fleet-id: tx-sender }
      {
        vehicle-count: vehicle-count,
        last-service-date: burn-block-height,
        maintenance-status: maintenance-status
      }
    )
    (ok true)
  )
)

(define-public (complete-cleaning (schedule-id uint))
  (let ((schedule (map-get? schedules { schedule-id: schedule-id })))
    (asserts! (is-some schedule) ERR-INVALID-SCHEDULE)
    (let ((current-schedule (unwrap! schedule ERR-INVALID-SCHEDULE)))
      (asserts! (is-eq tx-sender (get coordinator current-schedule)) ERR-UNAUTHORIZED)
      (map-set schedules
        { schedule-id: schedule-id }
        (merge current-schedule { status: "completed" })
      )
      (ok true)
    )
  )
)

(define-read-only (get-service (service-id uint))
  (map-get? services { service-id: service-id })
)

(define-read-only (get-schedule (schedule-id uint))
  (map-get? schedules { schedule-id: schedule-id })
)

(define-read-only (get-fleet-info (fleet-owner principal))
  (map-get? fleet-inventory { fleet-id: fleet-owner })
)
