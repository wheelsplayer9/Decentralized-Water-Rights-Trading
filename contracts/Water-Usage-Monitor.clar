(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_UNAUTHORIZED_REPORTER (err u400))
(define-constant ERR_INVALID_USAGE_AMOUNT (err u401))
(define-constant ERR_USAGE_PERIOD_NOT_FOUND (err u402))
(define-constant ERR_COMPLIANCE_VIOLATION (err u403))
(define-constant ERR_REPORTER_NOT_FOUND (err u404))



(define-data-var next-period-id uint u1)
(define-data-var penalty-rate uint u10)

(define-map authorized-reporters principal bool)
(define-map usage-periods 
  uint 
  {
    start-block: uint,
    end-block: uint,
    active: bool
  }
)

(define-map user-usage 
  { user: principal, period-id: uint }
  {
    total-usage: uint,
    rights-balance: uint,
    compliance-status: bool,
    penalty-applied: uint,
    last-updated: uint
  }
)

(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set authorized-reporters reporter true)
    (ok true)
  )
)

(define-public (revoke-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-delete authorized-reporters reporter)
    (ok true)
  )
)

(define-public (create-usage-period (duration-blocks uint))
  (let 
    (
      (period-id (var-get next-period-id))
      (start-block stacks-block-height)
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> duration-blocks u0) ERR_INVALID_USAGE_AMOUNT)
    
    (map-set usage-periods period-id {
      start-block: start-block,
      end-block: end-block,
      active: true
    })
    
    (var-set next-period-id (+ period-id u1))
    (ok period-id)
  )
)

(define-public (record-usage (user principal) (period-id uint) (usage-amount uint))
  (let 
    (
      (period (unwrap! (map-get? usage-periods period-id) ERR_USAGE_PERIOD_NOT_FOUND))
      (current-usage (default-to 
        { total-usage: u0, rights-balance: u0, compliance-status: true, penalty-applied: u0, last-updated: u0 }
        (map-get? user-usage { user: user, period-id: period-id })))
      (user-balance (contract-call? .Decentralized-Water get-water-balance user))
      (new-total-usage (+ (get total-usage current-usage) usage-amount))
    )
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR_UNAUTHORIZED_REPORTER)
    (asserts! (get active period) ERR_USAGE_PERIOD_NOT_FOUND)
    (asserts! (> usage-amount u0) ERR_INVALID_USAGE_AMOUNT)
    
    (map-set user-usage { user: user, period-id: period-id } {
      total-usage: new-total-usage,
      rights-balance: user-balance,
      compliance-status: (<= new-total-usage user-balance),
      penalty-applied: (if (<= new-total-usage user-balance) u0 
                         (/ (* (- new-total-usage user-balance) (var-get penalty-rate)) u100)),
      last-updated: stacks-block-height
    })
    
    (ok new-total-usage)
  )
)

(define-public (apply-compliance-penalty (user principal) (period-id uint))
  (let 
    (
      (usage-data (unwrap! (map-get? user-usage { user: user, period-id: period-id }) ERR_USAGE_PERIOD_NOT_FOUND))
      (penalty-amount (get penalty-applied usage-data))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (get compliance-status usage-data)) ERR_COMPLIANCE_VIOLATION)
    (asserts! (> penalty-amount u0) ERR_INVALID_USAGE_AMOUNT)
    
    (try! (contract-call? .Decentralized-Water transfer-water-rights penalty-amount user CONTRACT_OWNER))
    (ok penalty-amount)
  )
)

(define-public (set-penalty-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (<= new-rate u100) ERR_INVALID_USAGE_AMOUNT)
    (var-set penalty-rate new-rate)
    (ok new-rate)
  )
)

(define-read-only (get-usage-data (user principal) (period-id uint))
  (map-get? user-usage { user: user, period-id: period-id })
)

(define-read-only (get-usage-period (period-id uint))
  (map-get? usage-periods period-id)
)

(define-read-only (is-authorized-reporter (reporter principal))
  (default-to false (map-get? authorized-reporters reporter))
)

(define-read-only (get-compliance-status (user principal) (period-id uint))
  (match (map-get? user-usage { user: user, period-id: period-id })
    usage-data (get compliance-status usage-data)
    true
  )
)

(define-read-only (get-next-period-id)
  (var-get next-period-id)
)

(define-read-only (get-penalty-rate)
  (var-get penalty-rate)
)
