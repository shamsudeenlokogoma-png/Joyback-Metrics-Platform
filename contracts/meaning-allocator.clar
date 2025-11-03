;; Meaning Allocator
;; Schedules small acts with high ROI on aliveness
;; Optimizes resource allocation towards meaningful activities

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-activity-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-priority (err u203))
(define-constant err-already-completed (err u204))
(define-constant err-invalid-roi (err u205))
(define-constant err-schedule-conflict (err u206))

;; Data Variables
(define-data-var activity-counter uint u0)
(define-data-var total-completed uint u0)
(define-data-var allocation-active bool true)
(define-data-var min-roi-threshold uint u50)

;; Data Maps
(define-map activities
  { activity-id: uint }
  {
    creator: principal,
    title: (string-utf8 100),
    description: (string-utf8 256),
    aliveness-roi: uint,
    time-investment: uint,
    priority: uint,
    scheduled-time: uint,
    completed: bool,
    completion-time: uint,
    impact-score: uint
  }
)

(define-map user-allocations
  { user: principal }
  {
    total-activities: uint,
    completed-activities: uint,
    total-roi: uint,
    average-impact: uint,
    time-invested: uint
  }
)

(define-map priority-queue
  { user: principal, priority-level: uint }
  {
    activity-ids: (list 50 uint),
    count: uint
  }
)

(define-map daily-schedule
  { user: principal, day: uint }
  {
    scheduled-activities: (list 20 uint),
    total-time-allocated: uint,
    completion-rate: uint
  }
)

(define-map impact-categories
  { category: (string-ascii 50) }
  {
    total-activities: uint,
    average-roi: uint,
    completion-rate: uint
  }
)

;; Private Functions
(define-private (calculate-average (total uint) (count uint))
  (if (is-eq count u0)
    u0
    (/ total count)
  )
)

(define-private (increment-activity-counter)
  (let ((current (var-get activity-counter)))
    (var-set activity-counter (+ current u1))
    current
  )
)

(define-private (get-day-from-time (time uint))
  (/ time u86400)
)

(define-private (calculate-completion-rate (completed uint) (total uint))
  (if (is-eq total u0)
    u0
    (/ (* completed u100) total)
  )
)

(define-private (validate-roi (roi uint))
  (and (> roi u0) (<= roi u100))
)

;; Read-only Functions
(define-read-only (get-activity (activity-id uint))
  (ok (map-get? activities { activity-id: activity-id }))
)

(define-read-only (get-user-allocations (user principal))
  (ok (map-get? user-allocations { user: user }))
)

(define-read-only (get-priority-queue (user principal) (priority-level uint))
  (ok (map-get? priority-queue { user: user, priority-level: priority-level }))
)

(define-read-only (get-daily-schedule (user principal) (day uint))
  (ok (map-get? daily-schedule { user: user, day: day }))
)

(define-read-only (get-impact-category (category (string-ascii 50)))
  (ok (map-get? impact-categories { category: category }))
)

(define-read-only (get-total-completed)
  (ok (var-get total-completed))
)

(define-read-only (get-activity-counter)
  (ok (var-get activity-counter))
)

(define-read-only (is-allocation-active)
  (ok (var-get allocation-active))
)

(define-read-only (get-min-roi-threshold)
  (ok (var-get min-roi-threshold))
)

;; Public Functions
(define-public (create-activity
    (title (string-utf8 100))
    (description (string-utf8 256))
    (aliveness-roi uint)
    (time-investment uint)
    (priority uint)
    (scheduled-time uint)
  )
  (let
    (
      (activity-id (increment-activity-counter))
      (schedule-day (get-day-from-time scheduled-time))
      (user-data (default-to
        { total-activities: u0, completed-activities: u0, total-roi: u0, average-impact: u0, time-invested: u0 }
        (map-get? user-allocations { user: tx-sender })
      ))
    )
    ;; Validate inputs
    (asserts! (var-get allocation-active) err-unauthorized)
    (asserts! (validate-roi aliveness-roi) err-invalid-roi)
    (asserts! (>= aliveness-roi (var-get min-roi-threshold)) err-invalid-roi)
    (asserts! (and (> priority u0) (<= priority u10)) err-invalid-priority)
    
    ;; Create activity
    (map-set activities
      { activity-id: activity-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        aliveness-roi: aliveness-roi,
        time-investment: time-investment,
        priority: priority,
        scheduled-time: scheduled-time,
        completed: false,
        completion-time: u0,
        impact-score: u0
      }
    )
    
    ;; Update user allocations
    (map-set user-allocations
      { user: tx-sender }
      {
        total-activities: (+ (get total-activities user-data) u1),
        completed-activities: (get completed-activities user-data),
        total-roi: (+ (get total-roi user-data) aliveness-roi),
        average-impact: (get average-impact user-data),
        time-invested: (get time-invested user-data)
      }
    )
    
    ;; Update daily schedule
    (let ((schedule-data (default-to
            { scheduled-activities: (list), total-time-allocated: u0, completion-rate: u0 }
            (map-get? daily-schedule { user: tx-sender, day: schedule-day })
          )))
      (map-set daily-schedule
        { user: tx-sender, day: schedule-day }
        {
          scheduled-activities: (unwrap-panic (as-max-len? 
            (append (get scheduled-activities schedule-data) activity-id) u20)),
          total-time-allocated: (+ (get total-time-allocated schedule-data) time-investment),
          completion-rate: (get completion-rate schedule-data)
        }
      )
    )
    
    (ok activity-id)
  )
)

(define-public (complete-activity (activity-id uint) (impact-score uint))
  (let
    (
      (activity (map-get? activities { activity-id: activity-id }))
      (current-time stacks-block-height)
    )
    (asserts! (is-some activity) err-activity-not-found)
    (let ((activity-data (unwrap-panic activity)))
      (asserts! (is-eq (get creator activity-data) tx-sender) err-unauthorized)
      (asserts! (not (get completed activity-data)) err-already-completed)
      (asserts! (and (>= impact-score u0) (<= impact-score u100)) err-invalid-roi)
      
      ;; Update activity
      (map-set activities
        { activity-id: activity-id }
        {
          creator: (get creator activity-data),
          title: (get title activity-data),
          description: (get description activity-data),
          aliveness-roi: (get aliveness-roi activity-data),
          time-investment: (get time-investment activity-data),
          priority: (get priority activity-data),
          scheduled-time: (get scheduled-time activity-data),
          completed: true,
          completion-time: current-time,
          impact-score: impact-score
        }
      )
      
      ;; Update user allocations
      (let ((user-data (unwrap-panic (map-get? user-allocations { user: tx-sender }))))
        (let ((new-completed (+ (get completed-activities user-data) u1)))
          (map-set user-allocations
            { user: tx-sender }
            {
              total-activities: (get total-activities user-data),
              completed-activities: new-completed,
              total-roi: (get total-roi user-data),
              average-impact: (calculate-average 
                (+ (* (get average-impact user-data) (get completed-activities user-data)) impact-score)
                new-completed
              ),
              time-invested: (+ (get time-invested user-data) (get time-investment activity-data))
            }
          )
        )
      )
      
      ;; Increment global counter
      (var-set total-completed (+ (var-get total-completed) u1))
      
      (ok true)
    )
  )
)

(define-public (update-activity-priority (activity-id uint) (new-priority uint))
  (let ((activity (map-get? activities { activity-id: activity-id })))
    (asserts! (is-some activity) err-activity-not-found)
    (let ((activity-data (unwrap-panic activity)))
      (asserts! (is-eq (get creator activity-data) tx-sender) err-unauthorized)
      (asserts! (not (get completed activity-data)) err-already-completed)
      (asserts! (and (> new-priority u0) (<= new-priority u10)) err-invalid-priority)
      
      (map-set activities
        { activity-id: activity-id }
        {
          creator: (get creator activity-data),
          title: (get title activity-data),
          description: (get description activity-data),
          aliveness-roi: (get aliveness-roi activity-data),
          time-investment: (get time-investment activity-data),
          priority: new-priority,
          scheduled-time: (get scheduled-time activity-data),
          completed: (get completed activity-data),
          completion-time: (get completion-time activity-data),
          impact-score: (get impact-score activity-data)
        }
      )
      (ok true)
    )
  )
)

(define-public (toggle-allocation (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set allocation-active active)
    (ok active)
  )
)

(define-public (update-min-roi-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (and (> new-threshold u0) (<= new-threshold u100)) err-invalid-roi)
    (var-set min-roi-threshold new-threshold)
    (ok new-threshold)
  )
)

;; title: meaning-allocator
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

