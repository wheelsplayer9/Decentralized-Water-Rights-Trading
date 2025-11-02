(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INSUFFICIENT_BALANCE (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_LEASE_NOT_FOUND (err u600))
(define-constant ERR_LEASE_EXPIRED (err u601))
(define-constant ERR_LEASE_NOT_EXPIRED (err u602))
(define-constant ERR_NOT_LEASE_OWNER (err u603))
(define-constant ERR_INVALID_DURATION (err u604))
(define-constant ERR_LEASE_INACTIVE (err u605))

(define-data-var next-lease-id uint u1)

(define-map water-leases
  uint
  {
    lessor: principal,
    lessee: principal,
    amount: uint,
    lease-rate: uint,
    start-block: uint,
    end-block: uint,
    active: bool,
    total-payment: uint
  }
)

(define-public (create-lease (lessee principal) (amount uint) (lease-rate uint) (duration-blocks uint))
  (let
    (
      (lease-id (var-get next-lease-id))
      (user-balance (contract-call? .Decentralized-Water get-water-balance tx-sender))
      (total-payment (* lease-rate duration-blocks))
      (end-block (+ stacks-block-height duration-blocks))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (> duration-blocks u0) ERR_INVALID_DURATION)
    (asserts! (> lease-rate u0) ERR_INVALID_AMOUNT)
    (asserts! (>= user-balance amount) ERR_INSUFFICIENT_BALANCE)
    (asserts! (>= (stx-get-balance lessee) total-payment) ERR_INSUFFICIENT_BALANCE)
    
    (try! (stx-transfer? total-payment lessee tx-sender))
    (try! (contract-call? .Decentralized-Water transfer-water-rights amount tx-sender lessee))
    
    (map-set water-leases lease-id {
      lessor: tx-sender,
      lessee: lessee,
      amount: amount,
      lease-rate: lease-rate,
      start-block: stacks-block-height,
      end-block: end-block,
      active: true,
      total-payment: total-payment
    })
    
    (var-set next-lease-id (+ lease-id u1))
    (ok lease-id)
  )
)

(define-public (reclaim-lease (lease-id uint))
  (let
    (
      (lease (unwrap! (map-get? water-leases lease-id) ERR_LEASE_NOT_FOUND))
      (lessor (get lessor lease))
      (lessee (get lessee lease))
      (amount (get amount lease))
    )
    (asserts! (get active lease) ERR_LEASE_INACTIVE)
    (asserts! (>= stacks-block-height (get end-block lease)) ERR_LEASE_NOT_EXPIRED)
    
    (try! (contract-call? .Decentralized-Water transfer-water-rights amount lessee lessor))
    (map-set water-leases lease-id (merge lease { active: false }))
    (ok amount)
  )
)

(define-read-only (get-lease (lease-id uint))
  (map-get? water-leases lease-id)
)

(define-read-only (get-next-lease-id)
  (var-get next-lease-id)
)
