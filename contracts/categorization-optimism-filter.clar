;; categorization-optimism-filter
;; Maps spending categories with optimistic interpretations for morale accounting
;; Helps users understand their spending rationalization patterns

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-limit-exceeded (err u105))

;; Data Variables
(define-data-var total-mappings uint u0)
(define-data-var total-reclassifications uint u0)
(define-data-var global-stats-enabled bool true)

;; Data Maps
;; Stores category mappings: original -> rationalized
(define-map category-mappings
  { user: principal, original-category: (string-ascii 50) }
  { 
    rationalized-category: (string-ascii 50),
    justification: (string-ascii 200),
    created-at: uint,
    usage-count: uint
  }
)

;; Tracks user statistics
(define-map user-stats
  { user: principal }
  {
    total-categories: uint,
    total-reclassifications: uint,
    most-used-original: (string-ascii 50),
    most-used-rationalized: (string-ascii 50)
  }
)

;; Stores spending records with categories
(define-map spending-records
  { user: principal, record-id: uint }
  {
    amount: uint,
    original-category: (string-ascii 50),
    rationalized-category: (string-ascii 50),
    description: (string-ascii 200),
    timestamp: uint
  }
)

;; Tracks record count per user
(define-map user-record-count
  { user: principal }
  { count: uint }
)

;; Category usage tracking for analytics
(define-map category-usage
  { category: (string-ascii 50) }
  { usage-count: uint }
)

;; Private Functions

;; Increment total mappings counter
(define-private (increment-mappings)
  (begin
    (var-set total-mappings (+ (var-get total-mappings) u1))
    true
  )
)

;; Increment reclassifications counter
(define-private (increment-reclassifications)
  (begin
    (var-set total-reclassifications (+ (var-get total-reclassifications) u1))
    true
  )
)

;; Validate string is not empty
(define-private (is-valid-string (str (string-ascii 200)))
  (> (len str) u0)
)

;; Update category usage statistics
(define-private (update-category-usage (category (string-ascii 50)))
  (let
    (
      (current-usage (default-to { usage-count: u0 } 
        (map-get? category-usage { category: category })))
    )
    (map-set category-usage
      { category: category }
      { usage-count: (+ (get usage-count current-usage) u1) }
    )
    true
  )
)

;; Public Functions

;; Register a new category mapping
(define-public (register-category-mapping 
  (original-category (string-ascii 50))
  (rationalized-category (string-ascii 50))
  (justification (string-ascii 200)))
  (let
    (
      (mapping-key { user: tx-sender, original-category: original-category })
      (existing-mapping (map-get? category-mappings mapping-key))
    )
    (asserts! (is-valid-string original-category) err-invalid-input)
    (asserts! (is-valid-string rationalized-category) err-invalid-input)
    (asserts! (is-valid-string justification) err-invalid-input)
    (asserts! (is-none existing-mapping) err-already-exists)
    
    (map-set category-mappings
      mapping-key
      {
        rationalized-category: rationalized-category,
        justification: justification,
        created-at: stacks-block-height,
        usage-count: u0
      }
    )
    
    (increment-mappings)
    (update-category-usage original-category)
    (update-category-usage rationalized-category)
    
    ;; Update user stats
    (let
      (
        (current-stats (default-to 
          { total-categories: u0, total-reclassifications: u0, 
            most-used-original: "", most-used-rationalized: "" }
          (map-get? user-stats { user: tx-sender })))
      )
      (map-set user-stats
        { user: tx-sender }
        (merge current-stats { total-categories: (+ (get total-categories current-stats) u1) })
      )
    )
    
    (ok true)
  )
)

;; Record a spending with category mapping
(define-public (record-spending
  (amount uint)
  (original-category (string-ascii 50))
  (description (string-ascii 200)))
  (let
    (
      (mapping-key { user: tx-sender, original-category: original-category })
      (category-map (map-get? category-mappings mapping-key))
      (record-count-data (default-to { count: u0 } 
        (map-get? user-record-count { user: tx-sender })))
      (new-record-id (get count record-count-data))
    )
    (asserts! (> amount u0) err-invalid-input)
    (asserts! (is-valid-string original-category) err-invalid-input)
    (asserts! (is-some category-map) err-not-found)
    
    (let
      (
        (mapping (unwrap-panic category-map))
        (rationalized-cat (get rationalized-category mapping))
      )
      ;; Store spending record
      (map-set spending-records
        { user: tx-sender, record-id: new-record-id }
        {
          amount: amount,
          original-category: original-category,
          rationalized-category: rationalized-cat,
          description: description,
          timestamp: stacks-block-height
        }
      )
      
      ;; Update record count
      (map-set user-record-count
        { user: tx-sender }
        { count: (+ new-record-id u1) }
      )
      
      ;; Update mapping usage count
      (map-set category-mappings
        mapping-key
        (merge mapping { usage-count: (+ (get usage-count mapping) u1) })
      )
      
      (increment-reclassifications)
      
      ;; Update user reclassification stats
      (let
        (
          (current-stats (default-to 
            { total-categories: u0, total-reclassifications: u0, 
              most-used-original: "", most-used-rationalized: "" }
            (map-get? user-stats { user: tx-sender })))
        )
        (map-set user-stats
          { user: tx-sender }
          (merge current-stats { total-reclassifications: (+ (get total-reclassifications current-stats) u1) })
        )
      )
      
      (ok new-record-id)
    )
  )
)

;; Update an existing category mapping
(define-public (update-category-mapping
  (original-category (string-ascii 50))
  (new-rationalized-category (string-ascii 50))
  (new-justification (string-ascii 200)))
  (let
    (
      (mapping-key { user: tx-sender, original-category: original-category })
      (existing-mapping (map-get? category-mappings mapping-key))
    )
    (asserts! (is-valid-string new-rationalized-category) err-invalid-input)
    (asserts! (is-valid-string new-justification) err-invalid-input)
    (asserts! (is-some existing-mapping) err-not-found)
    
    (let
      (
        (mapping (unwrap-panic existing-mapping))
      )
      (map-set category-mappings
        mapping-key
        (merge mapping {
          rationalized-category: new-rationalized-category,
          justification: new-justification
        })
      )
      (ok true)
    )
  )
)

;; Delete a category mapping
(define-public (delete-category-mapping (original-category (string-ascii 50)))
  (let
    (
      (mapping-key { user: tx-sender, original-category: original-category })
      (existing-mapping (map-get? category-mappings mapping-key))
    )
    (asserts! (is-some existing-mapping) err-not-found)
    (map-delete category-mappings mapping-key)
    (ok true)
  )
)

;; Read-only Functions

;; Get category mapping for a user
(define-read-only (get-category-mapping (user principal) (original-category (string-ascii 50)))
  (map-get? category-mappings { user: user, original-category: original-category })
)

;; Get spending record
(define-read-only (get-spending-record (user principal) (record-id uint))
  (map-get? spending-records { user: user, record-id: record-id })
)

;; Get user statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-stats { user: user })
)

;; Get total mappings count
(define-read-only (get-total-mappings)
  (ok (var-get total-mappings))
)

;; Get total reclassifications count
(define-read-only (get-total-reclassifications)
  (ok (var-get total-reclassifications))
)

;; Get user record count
(define-read-only (get-user-record-count (user principal))
  (ok (default-to { count: u0 } (map-get? user-record-count { user: user })))
)

;; Get category usage statistics
(define-read-only (get-category-usage (category (string-ascii 50)))
  (map-get? category-usage { category: category })
)

;; Check if category mapping exists
(define-read-only (has-category-mapping (user principal) (original-category (string-ascii 50)))
  (is-some (map-get? category-mappings { user: user, original-category: original-category }))
)

;; Get global statistics enabled status
(define-read-only (is-stats-enabled)
  (ok (var-get global-stats-enabled))
)

;; title: categorization-optimism-filter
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

