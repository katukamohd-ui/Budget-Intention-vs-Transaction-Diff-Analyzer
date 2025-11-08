;; subscription-amnesia-resolver
;; Identifies and tracks forgotten subscriptions and trial memberships
;; Helps users discover the trials they forgot to cancel since 2019

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-status (err u205))

;; Subscription status constants
(define-constant status-active u1)
(define-constant status-cancelled u2)
(define-constant status-forgotten u3)
(define-constant status-trial u4)

;; Data Variables
(define-data-var total-subscriptions uint u0)
(define-data-var total-forgotten-subscriptions uint u0)
(define-data-var alert-threshold-months uint u3)

;; Data Maps
;; Stores subscription information
(define-map subscriptions
  { user: principal, subscription-id: uint }
  {
    service-name: (string-ascii 100),
    monthly-cost: uint,
    signup-year: uint,
    signup-month: uint,
    status: uint,
    last-used-block: uint,
    is-trial: bool,
    notes: (string-ascii 200)
  }
)

;; Tracks subscription count per user
(define-map user-subscription-count
  { user: principal }
  { count: uint }
)

;; User subscription statistics
(define-map user-subscription-stats
  { user: principal }
  {
    total-subscriptions: uint,
    active-subscriptions: uint,
    forgotten-subscriptions: uint,
    total-monthly-cost: uint,
    forgotten-monthly-cost: uint,
    oldest-forgotten-year: uint
  }
)

;; Service tracking for analytics
(define-map service-stats
  { service-name: (string-ascii 100) }
  {
    total-users: uint,
    average-forgotten-months: uint
  }
)

;; Forgotten subscription alerts
(define-map subscription-alerts
  { user: principal, subscription-id: uint }
  {
    alert-issued: bool,
    alert-block: uint,
    months-inactive: uint
  }
)

;; Private Functions

;; Increment total subscriptions counter
(define-private (increment-total-subscriptions)
  (begin
    (var-set total-subscriptions (+ (var-get total-subscriptions) u1))
    true
  )
)

;; Increment forgotten subscriptions counter
(define-private (increment-forgotten-subscriptions)
  (begin
    (var-set total-forgotten-subscriptions (+ (var-get total-forgotten-subscriptions) u1))
    true
  )
)

;; Validate service name is not empty
(define-private (is-valid-service-name (name (string-ascii 100)))
  (> (len name) u0)
)

;; Validate year is reasonable (>= 2000)
(define-private (is-valid-year (year uint))
  (and (>= year u2000) (<= year u2030))
)

;; Validate month (1-12)
(define-private (is-valid-month (month uint))
  (and (>= month u1) (<= month u12))
)

;; Validate subscription status
(define-private (is-valid-status (status uint))
  (or (is-eq status status-active)
      (or (is-eq status status-cancelled)
          (or (is-eq status status-forgotten)
              (is-eq status status-trial))))
)

;; Calculate months since signup (simplified)
(define-private (calculate-months-since (year uint) (month uint))
  (let
    (
      (current-year u2025)
      (current-month u1)
      (year-diff (- current-year year))
      (month-diff (if (>= current-month month)
                    (- current-month month)
                    (+ (- u12 month) current-month)))
    )
    (+ (* year-diff u12) month-diff)
  )
)

;; Update service statistics
(define-private (update-service-stats (service-name (string-ascii 100)))
  (let
    (
      (current-stats (default-to { total-users: u0, average-forgotten-months: u0 }
        (map-get? service-stats { service-name: service-name })))
    )
    (map-set service-stats
      { service-name: service-name }
      { total-users: (+ (get total-users current-stats) u1),
        average-forgotten-months: (get average-forgotten-months current-stats) }
    )
    true
  )
)

;; Public Functions

;; Register a new subscription
(define-public (register-subscription
  (service-name (string-ascii 100))
  (monthly-cost uint)
  (signup-year uint)
  (signup-month uint)
  (is-trial bool))
  (let
    (
      (count-data (default-to { count: u0 } 
        (map-get? user-subscription-count { user: tx-sender })))
      (new-subscription-id (get count count-data))
    )
    (asserts! (is-valid-service-name service-name) err-invalid-input)
    (asserts! (> monthly-cost u0) err-invalid-input)
    (asserts! (is-valid-year signup-year) err-invalid-input)
    (asserts! (is-valid-month signup-month) err-invalid-input)
    
    ;; Store subscription
    (map-set subscriptions
      { user: tx-sender, subscription-id: new-subscription-id }
      {
        service-name: service-name,
        monthly-cost: monthly-cost,
        signup-year: signup-year,
        signup-month: signup-month,
        status: (if is-trial status-trial status-active),
        last-used-block: stacks-block-height,
        is-trial: is-trial,
        notes: ""
      }
    )
    
    ;; Update count
    (map-set user-subscription-count
      { user: tx-sender }
      { count: (+ new-subscription-id u1) }
    )
    
    (increment-total-subscriptions)
    (update-service-stats service-name)
    
    ;; Update user stats
    (let
      (
        (current-stats (default-to
          { total-subscriptions: u0, active-subscriptions: u0,
            forgotten-subscriptions: u0, total-monthly-cost: u0,
            forgotten-monthly-cost: u0, oldest-forgotten-year: u0 }
          (map-get? user-subscription-stats { user: tx-sender })))
      )
      (map-set user-subscription-stats
        { user: tx-sender }
        (merge current-stats {
          total-subscriptions: (+ (get total-subscriptions current-stats) u1),
          active-subscriptions: (+ (get active-subscriptions current-stats) u1),
          total-monthly-cost: (+ (get total-monthly-cost current-stats) monthly-cost)
        })
      )
    )
    
    (ok new-subscription-id)
  )
)

;; Mark subscription as forgotten
(define-public (mark-as-forgotten (subscription-id uint))
  (let
    (
      (subscription-key { user: tx-sender, subscription-id: subscription-id })
      (subscription (map-get? subscriptions subscription-key))
    )
    (asserts! (is-some subscription) err-not-found)
    
    (let
      (
        (sub-data (unwrap-panic subscription))
        (months-since (calculate-months-since 
          (get signup-year sub-data) 
          (get signup-month sub-data)))
      )
      ;; Update subscription status
      (map-set subscriptions
        subscription-key
        (merge sub-data { status: status-forgotten })
      )
      
      ;; Create alert
      (map-set subscription-alerts
        subscription-key
        {
          alert-issued: true,
          alert-block: stacks-block-height,
          months-inactive: months-since
        }
      )
      
      (increment-forgotten-subscriptions)
      
      ;; Update user stats
      (let
        (
          (current-stats (default-to
            { total-subscriptions: u0, active-subscriptions: u0,
              forgotten-subscriptions: u0, total-monthly-cost: u0,
              forgotten-monthly-cost: u0, oldest-forgotten-year: u0 }
            (map-get? user-subscription-stats { user: tx-sender })))
        )
        (map-set user-subscription-stats
          { user: tx-sender }
          (merge current-stats {
            forgotten-subscriptions: (+ (get forgotten-subscriptions current-stats) u1),
            forgotten-monthly-cost: (+ (get forgotten-monthly-cost current-stats) 
              (get monthly-cost sub-data)),
            oldest-forgotten-year: (if (or (is-eq (get oldest-forgotten-year current-stats) u0)
                                          (< (get signup-year sub-data) (get oldest-forgotten-year current-stats)))
                                      (get signup-year sub-data)
                                      (get oldest-forgotten-year current-stats))
          })
        )
      )
      
      (ok true)
    )
  )
)

;; Cancel a subscription
(define-public (cancel-subscription (subscription-id uint))
  (let
    (
      (subscription-key { user: tx-sender, subscription-id: subscription-id })
      (subscription (map-get? subscriptions subscription-key))
    )
    (asserts! (is-some subscription) err-not-found)
    
    (let
      (
        (sub-data (unwrap-panic subscription))
      )
      (map-set subscriptions
        subscription-key
        (merge sub-data { status: status-cancelled })
      )
      
      ;; Update user stats - reduce active count
      (let
        (
          (current-stats (default-to
            { total-subscriptions: u0, active-subscriptions: u0,
              forgotten-subscriptions: u0, total-monthly-cost: u0,
              forgotten-monthly-cost: u0, oldest-forgotten-year: u0 }
            (map-get? user-subscription-stats { user: tx-sender })))
        )
        (map-set user-subscription-stats
          { user: tx-sender }
          (merge current-stats {
            active-subscriptions: (if (> (get active-subscriptions current-stats) u0)
                                    (- (get active-subscriptions current-stats) u1)
                                    u0)
          })
        )
      )
      
      (ok true)
    )
  )
)

;; Update subscription notes
(define-public (update-subscription-notes
  (subscription-id uint)
  (notes (string-ascii 200)))
  (let
    (
      (subscription-key { user: tx-sender, subscription-id: subscription-id })
      (subscription (map-get? subscriptions subscription-key))
    )
    (asserts! (is-some subscription) err-not-found)
    
    (let
      (
        (sub-data (unwrap-panic subscription))
      )
      (map-set subscriptions
        subscription-key
        (merge sub-data { notes: notes })
      )
      (ok true)
    )
  )
)

;; Update last used block
(define-public (mark-subscription-used (subscription-id uint))
  (let
    (
      (subscription-key { user: tx-sender, subscription-id: subscription-id })
      (subscription (map-get? subscriptions subscription-key))
    )
    (asserts! (is-some subscription) err-not-found)
    
    (let
      (
        (sub-data (unwrap-panic subscription))
      )
      (map-set subscriptions
        subscription-key
        (merge sub-data { last-used-block: stacks-block-height })
      )
      (ok true)
    )
  )
)

;; Read-only Functions

;; Get subscription details
(define-read-only (get-subscription (user principal) (subscription-id uint))
  (map-get? subscriptions { user: user, subscription-id: subscription-id })
)

;; Get user subscription count
(define-read-only (get-user-subscription-count (user principal))
  (ok (default-to { count: u0 } (map-get? user-subscription-count { user: user })))
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-subscription-stats { user: user })
)

;; Calculate total forgotten cost for user
(define-read-only (calculate-total-forgotten-cost (user principal))
  (ok (get forgotten-monthly-cost 
    (default-to
      { total-subscriptions: u0, active-subscriptions: u0,
        forgotten-subscriptions: u0, total-monthly-cost: u0,
        forgotten-monthly-cost: u0, oldest-forgotten-year: u0 }
      (map-get? user-subscription-stats { user: user }))))
)

;; Get subscription alert
(define-read-only (get-subscription-alert (user principal) (subscription-id uint))
  (map-get? subscription-alerts { user: user, subscription-id: subscription-id })
)

;; Get total subscriptions count
(define-read-only (get-total-subscriptions)
  (ok (var-get total-subscriptions))
)

;; Get total forgotten subscriptions
(define-read-only (get-total-forgotten-subscriptions)
  (ok (var-get total-forgotten-subscriptions))
)

;; Get service statistics
(define-read-only (get-service-stats (service-name (string-ascii 100)))
  (map-get? service-stats { service-name: service-name })
)

;; Check if subscription is forgotten
(define-read-only (is-subscription-forgotten (user principal) (subscription-id uint))
  (match (map-get? subscriptions { user: user, subscription-id: subscription-id })
    subscription (ok (is-eq (get status subscription) status-forgotten))
    (err err-not-found)
  )
)

;; Get alert threshold
(define-read-only (get-alert-threshold)
  (ok (var-get alert-threshold-months))
)

;; title: subscription-amnesia-resolver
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

