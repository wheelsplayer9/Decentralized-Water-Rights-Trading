(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_SELF_TRANSFER (err u103))
(define-constant ERR_INVALID_PRICE (err u104))
(define-constant ERR_LISTING_NOT_FOUND (err u105))
(define-constant ERR_NOT_LISTING_OWNER (err u106))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u107))
(define-constant ERR_AUCTION_NOT_FOUND (err u200))
(define-constant ERR_AUCTION_EXPIRED (err u201))
(define-constant ERR_AUCTION_NOT_EXPIRED (err u202))
(define-constant ERR_BID_TOO_LOW (err u203))
(define-constant ERR_NOT_AUCTION_OWNER (err u204))

(define-data-var next-escrow-id uint u1)

(define-constant ERR_ESCROW_NOT_FOUND (err u300))
(define-constant ERR_ESCROW_NOT_ACTIVE (err u301))
(define-constant ERR_RELEASE_TIME_NOT_REACHED (err u302))
(define-constant ERR_NOT_ESCROW_PARTY (err u303))
(define-constant ERR_CONDITIONS_NOT_MET (err u304))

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


(define-map water-auctions 
  uint 
  {
    seller: principal,
    amount: uint,
    starting-bid: uint,
    current-bid: uint,
    highest-bidder: (optional principal),
    end-block: uint,
    active: bool
  }
)

(define-data-var next-auction-id uint u1)

(define-public (create-auction (amount uint) (starting-bid uint) (duration-blocks uint))
  (let 
    (
      (auction-id (var-get next-auction-id))
      (user-balance (ft-get-balance water-rights tx-sender))
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> starting-bid u0) ERR_INVALID_PRICE)
    (asserts! (> duration-blocks u0) ERR_INVALID_AMOUNT)
    (asserts! (>= user-balance amount) ERR_INSUFFICIENT_BALANCE)
    
    (map-set water-auctions auction-id {
      seller: tx-sender,
      amount: amount,
      starting-bid: starting-bid,
      current-bid: starting-bid,
      highest-bidder: none,
      end-block: end-block,
      active: true
    })
    
    (var-set next-auction-id (+ auction-id u1))
    (ok auction-id)
  )
)

(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let 
    (
      (auction (unwrap! (map-get? water-auctions auction-id) ERR_AUCTION_NOT_FOUND))
      (current-bid (get current-bid auction))
      (highest-bidder (get highest-bidder auction))
    )
    (asserts! (get active auction) ERR_AUCTION_NOT_FOUND)
    (asserts! (< stacks-block-height (get end-block auction)) ERR_AUCTION_EXPIRED)
    (asserts! (not (is-eq tx-sender (get seller auction))) ERR_SELF_TRANSFER)
    (asserts! (> bid-amount current-bid) ERR_BID_TOO_LOW)
    (asserts! (>= (stx-get-balance tx-sender) bid-amount) ERR_INSUFFICIENT_PAYMENT)
    
    (match highest-bidder
      previous-bidder (try! (stx-transfer? current-bid contract-caller previous-bidder))
      true
    )
    
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    
    (map-set water-auctions auction-id 
      (merge auction { 
        current-bid: bid-amount, 
        highest-bidder: (some tx-sender) 
      }))
    
    (ok bid-amount)
  )
)

(define-public (finalize-auction (auction-id uint))
  (let 
    (
      (auction (unwrap! (map-get? water-auctions auction-id) ERR_AUCTION_NOT_FOUND))
      (seller (get seller auction))
      (amount (get amount auction))
      (final-bid (get current-bid auction))
      (winner (get highest-bidder auction))
    )
    (asserts! (get active auction) ERR_AUCTION_NOT_FOUND)
    (asserts! (>= stacks-block-height (get end-block auction)) ERR_AUCTION_NOT_EXPIRED)
    
    (map-set water-auctions auction-id (merge auction { active: false }))
    
    (match winner
      winning-bidder (begin
        (try! (as-contract (stx-transfer? final-bid tx-sender seller)))
        (try! (ft-transfer? water-rights amount seller winning-bidder))
        (ok true))
      (ok true)
    )
  )
)

(define-read-only (get-auction (auction-id uint))
  (map-get? water-auctions auction-id)
)

(define-read-only (get-next-auction-id)
  (var-get next-auction-id)
)

(define-map water-escrows 
  uint 
  {
    depositor: principal,
    beneficiary: principal,
    amount: uint,
    release-block: uint,
    conditions-met: bool,
    active: bool,
    arbiter: (optional principal)
  }
)


(define-public (create-escrow (beneficiary principal) (amount uint) (release-block uint) (arbiter (optional principal)))
  (let 
    (
      (escrow-id (var-get next-escrow-id))
      (user-balance (ft-get-balance water-rights tx-sender))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> release-block stacks-block-height) ERR_INVALID_AMOUNT)
    (asserts! (>= user-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (not (is-eq tx-sender beneficiary)) ERR_SELF_TRANSFER)
    
    (try! (ft-transfer? water-rights amount tx-sender (as-contract tx-sender)))
    
    (map-set water-escrows escrow-id {
      depositor: tx-sender,
      beneficiary: beneficiary,
      amount: amount,
      release-block: release-block,
      conditions-met: false,
      active: true,
      arbiter: arbiter
    })
    
    (var-set next-escrow-id (+ escrow-id u1))
    (ok escrow-id)
  )
)

(define-public (release-escrow (escrow-id uint))
  (let 
    (
      (escrow (unwrap! (map-get? water-escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (beneficiary (get beneficiary escrow))
      (amount (get amount escrow))
    )
    (asserts! (get active escrow) ERR_ESCROW_NOT_ACTIVE)
    (asserts! (>= stacks-block-height (get release-block escrow)) ERR_RELEASE_TIME_NOT_REACHED)
    (asserts! (get conditions-met escrow) ERR_CONDITIONS_NOT_MET)
    
    (try! (as-contract (ft-transfer? water-rights amount tx-sender beneficiary)))
    (map-set water-escrows escrow-id (merge escrow { active: false }))
    (ok amount)
  )
)

(define-public (set-escrow-conditions (escrow-id uint) (conditions-met bool))
  (let 
    (
      (escrow (unwrap! (map-get? water-escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (depositor (get depositor escrow))
      (arbiter (get arbiter escrow))
    )
    (asserts! (get active escrow) ERR_ESCROW_NOT_ACTIVE)
    (asserts! (or (is-eq tx-sender depositor) 
                  (match arbiter some-arbiter (is-eq tx-sender some-arbiter) false)) 
              ERR_NOT_ESCROW_PARTY)
    
    (map-set water-escrows escrow-id (merge escrow { conditions-met: conditions-met }))
    (ok conditions-met)
  )
)

(define-public (cancel-escrow (escrow-id uint))
  (let 
    (
      (escrow (unwrap! (map-get? water-escrows escrow-id) ERR_ESCROW_NOT_FOUND))
      (depositor (get depositor escrow))
      (amount (get amount escrow))
    )
    (asserts! (get active escrow) ERR_ESCROW_NOT_ACTIVE)
    (asserts! (is-eq tx-sender depositor) ERR_NOT_ESCROW_PARTY)
    
    (try! (as-contract (ft-transfer? water-rights amount tx-sender depositor)))
    (map-set water-escrows escrow-id (merge escrow { active: false }))
    (ok amount)
  )
)

(define-read-only (get-escrow (escrow-id uint))
  (map-get? water-escrows escrow-id)
)

(define-read-only (get-next-escrow-id)
  (var-get next-escrow-id)
)
