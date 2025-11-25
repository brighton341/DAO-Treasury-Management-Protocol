;; DAO Treasury Management Protocol
;; Decentralized fund allocation system

(define-trait governance-token
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-name () (response (string-ascii 32) uint))
    (get-symbol () (response (string-ascii 10) uint))
    (get-decimals () (response uint uint))
    (get-balance (principal) (response uint uint))
    (get-total-supply () (response uint uint))
    (get-token-uri () (response (optional (string-utf8 256)) uint))
  )
)

(define-constant DAO_CREATOR tx-sender)
(define-constant ERR_NO_PERMISSION (err u400))
(define-constant ERR_EMPTY_TREASURY (err u401))
(define-constant ERR_NULL_VALUE (err u402))
(define-constant ERR_TREASURY_FROZEN (err u403))
(define-constant ERR_MEMBER_REGISTERED (err u404))
(define-constant ERR_NOT_MEMBER (err u405))
(define-constant ERR_RECIPIENT_INVALID (err u406))
(define-constant ERR_ALLOCATION_EXISTS (err u407))

(define-fungible-token governance-shares u50000000000000)

(define-data-var dao-title (string-ascii 32) "DAOTreasury")
(define-data-var dao-symbol (string-ascii 10) "DTM")
(define-data-var share-decimals uint u6)
(define-data-var info-link (optional (string-utf8 256)) none)
(define-data-var treasury-open bool true)

(define-map dao-members principal bool)
(define-map fund-allocations 
  { allocation-id: (buff 32), category: uint }
  { 
    proposer: principal,
    beneficiary-info: (buff 64),
    allocation-amount: uint,
    proposal-height: uint,
    disbursed: bool
  }
)

(define-map disbursement-log
  { tx-id: (buff 32), category: uint }
  {
    receiver: principal,
    amount-sent: uint,
    log-height: uint,
    confirmed: bool
  }
)

(define-data-var allocation-nonce uint u0)

(define-private (verify-recipient (addr principal))
  (not (is-eq addr (as-contract tx-sender)))
)

(define-read-only (get-name)
  (ok (var-get dao-title))
)

(define-read-only (get-symbol)
  (ok (var-get dao-symbol))
)

(define-read-only (get-decimals)
  (ok (var-get share-decimals))
)

(define-read-only (get-balance (member principal))
  (ok (ft-get-balance governance-shares member))
)

(define-read-only (get-total-supply)
  (ok (ft-get-supply governance-shares))
)

(define-read-only (get-token-uri)
  (ok (var-get info-link))
)

(define-read-only (is-member (address principal))
  (default-to false (map-get? dao-members address))
)

(define-read-only (treasury-status)
  (ok (var-get treasury-open))
)

(define-read-only (lookup-allocation (allocation-id (buff 32)) (category uint))
  (map-get? fund-allocations { allocation-id: allocation-id, category: category })
)

(define-read-only (lookup-disbursement (tx-id (buff 32)) (category uint))
  (map-get? disbursement-log { tx-id: tx-id, category: category })
)

(define-public (transfer (shares uint) (owner principal) (receiver principal) (memo (optional (buff 34))))
  (begin
    (asserts! (or (is-eq tx-sender owner) (is-eq contract-caller owner)) ERR_NO_PERMISSION)
    (asserts! (> shares u0) ERR_NULL_VALUE)
    (asserts! (verify-recipient receiver) ERR_RECIPIENT_INVALID)
    (try! (ft-transfer? governance-shares shares owner receiver))
    (match memo note (print note) 0x)
    (ok true)
  )
)

(define-public (issue-shares (shares uint) (receiver principal))
  (begin
    (asserts! (is-eq tx-sender DAO_CREATOR) ERR_NO_PERMISSION)
    (asserts! (> shares u0) ERR_NULL_VALUE)
    (asserts! (verify-recipient receiver) ERR_RECIPIENT_INVALID)
    (ft-mint? governance-shares shares receiver)
  )
)

(define-public (redeem-shares (shares uint) (holder principal))
  (begin
    (asserts! (or (is-eq tx-sender holder) (is-eq tx-sender DAO_CREATOR)) ERR_NO_PERMISSION)
    (asserts! (> shares u0) ERR_NULL_VALUE)
    (ft-burn? governance-shares shares holder)
  )
)

(define-public (register-member (member principal))
  (begin
    (asserts! (is-eq tx-sender DAO_CREATOR) ERR_NO_PERMISSION)
    (asserts! (verify-recipient member) ERR_RECIPIENT_INVALID)
    (ok (map-set dao-members member true))
  )
)

(define-public (remove-member (member principal))
  (begin
    (asserts! (is-eq tx-sender DAO_CREATOR) ERR_NO_PERMISSION)
    (asserts! (verify-recipient member) ERR_RECIPIENT_INVALID)
    (ok (map-set dao-members member false))
  )
)

(define-public (freeze-treasury)
  (begin
    (asserts! (is-eq tx-sender DAO_CREATOR) ERR_NO_PERMISSION)
    (ok (var-set treasury-open (not (var-get treasury-open))))
  )
)

(define-public (propose-allocation (amount uint) (category uint) (beneficiary-data (buff 64)))
  (let
    (
      (current-nonce (var-get allocation-nonce))
      (alloc-id (sha256 (concat 
                   (concat (unwrap-panic (to-consensus-buff? tx-sender)) 
                           (unwrap-panic (to-consensus-buff? amount))) 
                   (unwrap-panic (to-consensus-buff? current-nonce)))))
    )
    (asserts! (var-get treasury-open) ERR_TREASURY_FROZEN)
    (asserts! (> amount u0) ERR_NULL_VALUE)
    (asserts! (> category u0) ERR_NULL_VALUE)
    (asserts! (> (len beneficiary-data) u0) ERR_RECIPIENT_INVALID)
    (asserts! (is-none (map-get? fund-allocations { allocation-id: alloc-id, category: category })) ERR_ALLOCATION_EXISTS)
    
    (try! (ft-burn? governance-shares amount tx-sender))
    
    (map-set fund-allocations
      { allocation-id: alloc-id, category: category }
      {
        proposer: tx-sender,
        beneficiary-info: beneficiary-data,
        allocation-amount: amount,
        proposal-height: block-height,
        disbursed: true
      }
    )
    
    (var-set allocation-nonce (+ current-nonce u1))
    
    (print {
      event: "allocation-proposed",
      alloc-id: alloc-id,
      proposer: tx-sender,
      beneficiary: beneficiary-data,
      amount: amount,
      category: category
    })
    
    (ok alloc-id)
  )
)

(define-public (execute-disbursement (amount uint) (receiver principal) (category uint) (reference (buff 32)))
  (begin
    (asserts! (var-get treasury-open) ERR_TREASURY_FROZEN)
    (asserts! (is-member tx-sender) ERR_NO_PERMISSION)
    (asserts! (> amount u0) ERR_NULL_VALUE)
    (asserts! (verify-recipient receiver) ERR_RECIPIENT_INVALID)
    (asserts! (> category u0) ERR_NULL_VALUE)
    (asserts! (> (len reference) u0) ERR_NULL_VALUE)
    (asserts! (is-none (map-get? disbursement-log { tx-id: reference, category: category })) ERR_ALLOCATION_EXISTS)
    
    (try! (ft-mint? governance-shares amount receiver))
    
    (map-set disbursement-log
      { tx-id: reference, category: category }
      {
        receiver: receiver,
        amount-sent: amount,
        log-height: block-height,
        confirmed: true
      }
    )
    
    (print {
      event: "funds-disbursed",
      tx-id: reference,
      receiver: receiver,
      amount: amount,
      category: category
    })
    
    (ok true)
  )
)

(define-public (update-info (new-link (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender DAO_CREATOR) ERR_NO_PERMISSION)
    (match new-link
      link (var-set info-link (some link))
      (var-set info-link none)
    )
    (ok true)
  )
)

(begin
  (try! (ft-mint? governance-shares u25000000000000 DAO_CREATOR))
)