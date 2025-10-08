(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_RATING (err u500))
(define-constant ERR_SELF_RATING (err u501))
(define-constant ERR_DUPLICATE_RATING (err u502))
(define-constant ERR_DISPUTE_NOT_FOUND (err u503))
(define-constant ERR_DISPUTE_RESOLVED (err u504))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u505))
(define-constant ERR_NOT_DISPUTE_PARTY (err u506))

(define-data-var next-dispute-id uint u1)
(define-data-var min-collateral-amount uint u1000)

(define-map user-reputation
  principal
  {
    total-score: uint,
    rating-count: uint,
    dispute-count: uint,
    resolved-favorably: uint,
    last-updated: uint
  }
)

(define-map transaction-ratings
  { rater: principal, rated: principal, transaction-ref: uint }
  {
    score: uint,
    block-height: uint
  }
)

(define-map disputes
  uint
  {
    claimant: principal,
    respondent: principal,
    arbiter: (optional principal),
    collateral: uint,
    description-hash: (buff 32),
    status: (string-ascii 20),
    resolution-block: uint,
    winner: (optional principal)
  }
)

(define-public (rate-transaction (rated-party principal) (transaction-ref uint) (score uint))
  (let
    (
      (current-rep (default-to
        { total-score: u0, rating-count: u0, dispute-count: u0, resolved-favorably: u0, last-updated: u0 }
        (map-get? user-reputation rated-party)))
      (new-total-score (+ (get total-score current-rep) score))
      (new-rating-count (+ (get rating-count current-rep) u1))
    )
    (asserts! (not (is-eq tx-sender rated-party)) ERR_SELF_RATING)
    (asserts! (and (>= score u1) (<= score u5)) ERR_INVALID_RATING)
    (asserts! (is-none (map-get? transaction-ratings { rater: tx-sender, rated: rated-party, transaction-ref: transaction-ref })) ERR_DUPLICATE_RATING)
    
    (map-set transaction-ratings { rater: tx-sender, rated: rated-party, transaction-ref: transaction-ref }
      { score: score, block-height: stacks-block-height })
    
    (map-set user-reputation rated-party
      (merge current-rep { 
        total-score: new-total-score, 
        rating-count: new-rating-count,
        last-updated: stacks-block-height
      }))
    
    (ok new-total-score)
  )
)

(define-public (open-dispute (respondent principal) (description-hash (buff 32)))
  (let
    (
      (dispute-id (var-get next-dispute-id))
      (collateral (var-get min-collateral-amount))
    )
    (asserts! (not (is-eq tx-sender respondent)) ERR_SELF_RATING)
    (asserts! (>= (stx-get-balance tx-sender) collateral) ERR_INSUFFICIENT_COLLATERAL)
    
    (try! (stx-transfer? collateral tx-sender (as-contract tx-sender)))
    
    (map-set disputes dispute-id {
      claimant: tx-sender,
      respondent: respondent,
      arbiter: none,
      collateral: collateral,
      description-hash: description-hash,
      status: "open",
      resolution-block: u0,
      winner: none
    })
    
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (assign-arbiter (dispute-id uint) (arbiter-address principal))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status dispute) "open") ERR_DISPUTE_RESOLVED)
    
    (map-set disputes dispute-id (merge dispute { 
      arbiter: (some arbiter-address),
      status: "under-review"
    }))
    
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint) (winner principal))
  (let
    (
      (dispute (unwrap! (map-get? disputes dispute-id) ERR_DISPUTE_NOT_FOUND))
      (arbiter (unwrap! (get arbiter dispute) ERR_UNAUTHORIZED))
      (claimant (get claimant dispute))
      (respondent (get respondent dispute))
      (collateral (get collateral dispute))
      (loser (if (is-eq winner claimant) respondent claimant))
      (loser-rep (default-to
        { total-score: u0, rating-count: u0, dispute-count: u0, resolved-favorably: u0, last-updated: u0 }
        (map-get? user-reputation loser)))
      (winner-rep (default-to
        { total-score: u0, rating-count: u0, dispute-count: u0, resolved-favorably: u0, last-updated: u0 }
        (map-get? user-reputation winner)))
    )
    (asserts! (is-eq tx-sender arbiter) ERR_NOT_DISPUTE_PARTY)
    (asserts! (or (is-eq winner claimant) (is-eq winner respondent)) ERR_NOT_DISPUTE_PARTY)
    (asserts! (is-eq (get status dispute) "under-review") ERR_DISPUTE_RESOLVED)
    
    (try! (as-contract (stx-transfer? collateral tx-sender winner)))
    
    (map-set disputes dispute-id (merge dispute {
      status: "resolved",
      resolution-block: stacks-block-height,
      winner: (some winner)
    }))
    
    (map-set user-reputation loser
      (merge loser-rep { 
        dispute-count: (+ (get dispute-count loser-rep) u1),
        last-updated: stacks-block-height
      }))
    
    (map-set user-reputation winner
      (merge winner-rep { 
        resolved-favorably: (+ (get resolved-favorably winner-rep) u1),
        last-updated: stacks-block-height
      }))
    
    (ok winner)
  )
)

(define-read-only (get-reputation-score (user principal))
  (match (map-get? user-reputation user)
    rep (if (> (get rating-count rep) u0)
          (ok (/ (get total-score rep) (get rating-count rep)))
          (ok u0))
    (ok u0)
  )
)

(define-read-only (get-full-reputation (user principal))
  (map-get? user-reputation user)
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes dispute-id)
)

(define-read-only (get-transaction-rating (rater principal) (rated principal) (transaction-ref uint))
  (map-get? transaction-ratings { rater: rater, rated: rated, transaction-ref: transaction-ref })
)