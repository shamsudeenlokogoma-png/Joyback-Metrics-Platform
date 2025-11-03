;; Serotonin Telemetry Agent
;; Emits structured logs for smiles-per-hour
;; Tracks positive life events and happiness metrics

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-metric (err u101))
(define-constant err-event-not-found (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-score (err u104))
(define-constant err-already-exists (err u105))

;; Data Variables
(define-data-var event-counter uint u0)
(define-data-var total-smiles uint u0)
(define-data-var platform-active bool true)

;; Data Maps
(define-map events
  { event-id: uint }
  {
    user: principal,
    event-type: (string-ascii 50),
    happiness-score: uint,
    timestamp: uint,
    description: (string-utf8 256),
    is-public: bool
  }
)

(define-map user-metrics
  { user: principal }
  {
    total-events: uint,
    total-happiness: uint,
    average-score: uint,
    last-event-time: uint,
    streak-days: uint
  }
)

(define-map event-categories
  { category: (string-ascii 50) }
  {
    total-count: uint,
    active: bool
  }
)

(define-map daily-aggregates
  { user: principal, day: uint }
  {
    events-count: uint,
    happiness-total: uint,
    smiles-per-hour: uint
  }
)

;; Private Functions
(define-private (calculate-average (total uint) (count uint))
  (if (is-eq count u0)
    u0
    (/ total count)
  )
)

(define-private (increment-event-counter)
  (let ((current (var-get event-counter)))
    (var-set event-counter (+ current u1))
    current
  )
)

(define-private (get-day-from-timestamp (timestamp uint))
  (/ timestamp u86400) ;; Convert to days (86400 seconds per day)
)

(define-private (calculate-smiles-per-hour (event-count uint) (hours uint))
  (if (is-eq hours u0)
    u0
    (/ (* event-count u100) hours) ;; Multiply by 100 for precision
  )
)

;; Read-only Functions
(define-read-only (get-event (event-id uint))
  (ok (map-get? events { event-id: event-id }))
)

(define-read-only (get-user-metrics (user principal))
  (ok (map-get? user-metrics { user: user }))
)

(define-read-only (get-event-category (category (string-ascii 50)))
  (ok (map-get? event-categories { category: category }))
)

(define-read-only (get-daily-aggregate (user principal) (day uint))
  (ok (map-get? daily-aggregates { user: user, day: day }))
)

(define-read-only (get-total-smiles)
  (ok (var-get total-smiles))
)

(define-read-only (get-event-counter)
  (ok (var-get event-counter))
)

(define-read-only (is-platform-active)
  (ok (var-get platform-active))
)

(define-read-only (get-user-average-happiness (user principal))
  (let ((metrics (map-get? user-metrics { user: user })))
    (match metrics
      metric (ok (get average-score metric))
      (ok u0)
    )
  )
)

;; Public Functions
(define-public (log-event 
    (event-type (string-ascii 50))
    (happiness-score uint)
    (description (string-utf8 256))
    (is-public bool)
  )
  (let
    (
      (event-id (increment-event-counter))
      (current-time stacks-block-height)
      (current-day (get-day-from-timestamp current-time))
      (user-data (default-to 
        { total-events: u0, total-happiness: u0, average-score: u0, last-event-time: u0, streak-days: u0 }
        (map-get? user-metrics { user: tx-sender })
      ))
      (new-total-events (+ (get total-events user-data) u1))
      (new-total-happiness (+ (get total-happiness user-data) happiness-score))
    )
    ;; Validate inputs
    (asserts! (var-get platform-active) err-invalid-metric)
    (asserts! (and (> happiness-score u0) (<= happiness-score u100)) err-invalid-score)
    
    ;; Store event
    (map-set events
      { event-id: event-id }
      {
        user: tx-sender,
        event-type: event-type,
        happiness-score: happiness-score,
        timestamp: current-time,
        description: description,
        is-public: is-public
      }
    )
    
    ;; Update user metrics
    (map-set user-metrics
      { user: tx-sender }
      {
        total-events: new-total-events,
        total-happiness: new-total-happiness,
        average-score: (calculate-average new-total-happiness new-total-events),
        last-event-time: current-time,
        streak-days: (get streak-days user-data)
      }
    )
    
    ;; Update category count
    (let ((cat-data (default-to { total-count: u0, active: true } (map-get? event-categories { category: event-type }))))
      (map-set event-categories
        { category: event-type }
        { total-count: (+ (get total-count cat-data) u1), active: true }
      )
    )
    
    ;; Update daily aggregate
    (let ((daily-data (default-to { events-count: u0, happiness-total: u0, smiles-per-hour: u0 } 
                                   (map-get? daily-aggregates { user: tx-sender, day: current-day }))))
      (map-set daily-aggregates
        { user: tx-sender, day: current-day }
        {
          events-count: (+ (get events-count daily-data) u1),
          happiness-total: (+ (get happiness-total daily-data) happiness-score),
          smiles-per-hour: (calculate-smiles-per-hour (+ (get events-count daily-data) u1) u24)
        }
      )
    )
    
    ;; Increment total smiles
    (var-set total-smiles (+ (var-get total-smiles) happiness-score))
    
    (ok event-id)
  )
)

(define-public (activate-event-category (category (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((cat-data (default-to { total-count: u0, active: false } (map-get? event-categories { category: category }))))
      (map-set event-categories
        { category: category }
        { total-count: (get total-count cat-data), active: true }
      )
      (ok true)
    )
  )
)

(define-public (deactivate-event-category (category (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((cat-data (map-get? event-categories { category: category })))
      (asserts! (is-some cat-data) err-invalid-metric)
      (map-set event-categories
        { category: category }
        { total-count: (get total-count (unwrap-panic cat-data)), active: false }
      )
      (ok true)
    )
  )
)

(define-public (toggle-platform (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set platform-active active)
    (ok active)
  )
)

(define-public (update-user-streak (user principal) (new-streak uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (let ((user-data (map-get? user-metrics { user: user })))
      (asserts! (is-some user-data) err-invalid-metric)
      (let ((data (unwrap-panic user-data)))
        (map-set user-metrics
          { user: user }
          {
            total-events: (get total-events data),
            total-happiness: (get total-happiness data),
            average-score: (get average-score data),
            last-event-time: (get last-event-time data),
            streak-days: new-streak
          }
        )
        (ok true)
      )
    )
  )
)

;; title: serotonin-telemetry-agent
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

