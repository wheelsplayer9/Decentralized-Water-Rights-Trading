(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_SELF_TRANSFER (err u103))
(define-constant ERR_INVALID_PRICE (err u104))
(define-constant ERR_LISTING_NOT_FOUND (err u105))
(define-constant ERR_NOT_LISTING_OWNER (err u106))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u107))

(define-fungible-token water-rights)

(define-map user-balances principal uint)
(define-map water-listings 
  uint 
  {
    seller: principal,
    amount: uint,
    price-per-unit: uint,
    active: bool
  }
)

(define-data-var next-listing-id uint u1)
(define-data-var total-supply uint u0)

(define-public (mint-water-rights (recipient principal) (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-mint? water-rights amount recipient))
    (var-set total-supply (+ (var-get total-supply) amount))
    (ok amount)
  )
)

(define-public (transfer-water-rights (amount uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR_UNAUTHORIZED)
    (asserts! (not (is-eq sender recipient)) ERR_SELF_TRANSFER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (ft-transfer? water-rights amount sender recipient))
    (ok true)
  )
)

(define-public (create-listing (amount uint) (price-per-unit uint))
  (let 
    (
      (listing-id (var-get next-listing-id))
      (user-balance (ft-get-balance water-rights tx-sender))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> price-per-unit u0) ERR_INVALID_PRICE)
    (asserts! (>= user-balance amount) ERR_INSUFFICIENT_BALANCE)
    
    (map-set water-listings listing-id {
      seller: tx-sender,
      amount: amount,
      price-per-unit: price-per-unit,
      active: true
    })
    
    (var-set next-listing-id (+ listing-id u1))
    (ok listing-id)
  )
)

(define-public (cancel-listing (listing-id uint))
  (let 
    (
      (listing (unwrap! (map-get? water-listings listing-id) ERR_LISTING_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_LISTING_OWNER)
    (asserts! (get active listing) ERR_LISTING_NOT_FOUND)
    
    (map-set water-listings listing-id (merge listing { active: false }))
    (ok true)
  )
)

(define-public (purchase-water-rights (listing-id uint) (amount uint))
  (let 
    (
      (listing (unwrap! (map-get? water-listings listing-id) ERR_LISTING_NOT_FOUND))
      (seller (get seller listing))
      (listing-amount (get amount listing))
      (price-per-unit (get price-per-unit listing))
      (total-cost (* amount price-per-unit))
    )
    (asserts! (get active listing) ERR_LISTING_NOT_FOUND)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount listing-amount) ERR_INVALID_AMOUNT)
    (asserts! (not (is-eq tx-sender seller)) ERR_SELF_TRANSFER)
    (asserts! (>= (stx-get-balance tx-sender) total-cost) ERR_INSUFFICIENT_PAYMENT)
    
    (try! (stx-transfer? total-cost tx-sender seller))
    (try! (ft-transfer? water-rights amount seller tx-sender))
    
    (if (is-eq amount listing-amount)
      (map-set water-listings listing-id (merge listing { active: false }))
      (map-set water-listings listing-id (merge listing { amount: (- listing-amount amount) }))
    )
    
    (ok amount)
  )
)

(define-public (update-listing-price (listing-id uint) (new-price-per-unit uint))
  (let 
    (
      (listing (unwrap! (map-get? water-listings listing-id) ERR_LISTING_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get seller listing)) ERR_NOT_LISTING_OWNER)
    (asserts! (get active listing) ERR_LISTING_NOT_FOUND)
    (asserts! (> new-price-per-unit u0) ERR_INVALID_PRICE)
    
    (map-set water-listings listing-id (merge listing { price-per-unit: new-price-per-unit }))
    (ok true)
  )
)

(define-read-only (get-water-balance (user principal))
  (ft-get-balance water-rights user)
)

(define-read-only (get-listing (listing-id uint))
  (map-get? water-listings listing-id)
)

(define-read-only (get-total-supply)
  (var-get total-supply)
)

(define-read-only (get-next-listing-id)
  (var-get next-listing-id)
)

(define-read-only (calculate-purchase-cost (listing-id uint) (amount uint))
  (match (map-get? water-listings listing-id)
    listing (ok (* amount (get price-per-unit listing)))
    ERR_LISTING_NOT_FOUND
  )
)

(define-public (batch-transfer (recipients (list 10 { recipient: principal, amount: uint })))
  (fold check-and-transfer recipients (ok true))
)

(define-private (check-and-transfer (transfer-data { recipient: principal, amount: uint }) (previous-result (response bool uint)))
  (match previous-result
    success (transfer-water-rights (get amount transfer-data) tx-sender (get recipient transfer-data))
    error (err error)
  )
)

(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok true)
  )
)

(define-read-only (get-contract-info)
  {
    total-supply: (var-get total-supply),
    next-listing-id: (var-get next-listing-id),
    contract-owner: CONTRACT_OWNER
  }
)
