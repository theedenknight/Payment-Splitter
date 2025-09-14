;; Payment Splitter Smart Contract - Security Enhanced
;; A robust contract for splitting payments among multiple recipients

;; Trait definition for fungible tokens
(define-trait ft-trait
  (
    (transfer (uint principal principal (optional (buff 34))) (response bool uint))
    (get-balance (principal) (response uint uint))
  )
)

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u100))
(define-constant ERR_INVALID_RECIPIENT (err u101))
(define-constant ERR_INVALID_SHARE (err u102))
(define-constant ERR_RECIPIENT_EXISTS (err u103))
(define-constant ERR_RECIPIENT_NOT_FOUND (err u104))
(define-constant ERR_NO_PAYMENT_DUE (err u105))
(define-constant ERR_INSUFFICIENT_BALANCE (err u106))
(define-constant ERR_INVALID_AMOUNT (err u107))
(define-constant ERR_TRANSFER_FAILED (err u108))
(define-constant ERR_CONTRACT_PAUSED (err u109))
(define-constant ERR_INVALID_TOKEN (err u110))
(define-constant ERR_ZERO_TOTAL_SHARES (err u111))

;; Additional security constants
(define-constant MAX_SHARES u1000000) ;; Maximum shares per recipient
(define-constant MAX_RECIPIENTS u100) ;; Maximum number of recipients

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-shares uint u0)
(define-data-var total-released uint u0)
(define-data-var recipient-count uint u0)

;; Data Maps
(define-map recipients principal 
  {
    shares: uint,
    released: uint,
    active: bool
  }
)

(define-map recipient-list uint principal)

(define-map token-released 
  {token: principal, recipient: principal} 
  uint
)

(define-map total-token-released principal uint)

;; Approved token contracts (whitelist for security)
(define-map approved-tokens principal bool)

;; Read-only functions

;; Get recipient information
(define-read-only (get-recipient-info (recipient principal))
  (map-get? recipients recipient)
)

;; Get recipient by index
(define-read-only (get-recipient-by-index (index uint))
  (map-get? recipient-list index)
)

;; Get total shares
(define-read-only (get-total-shares)
  (var-get total-shares)
)

;; Get total released amount
(define-read-only (get-total-released)
  (var-get total-released)
)

;; Get recipient count
(define-read-only (get-recipient-count)
  (var-get recipient-count)
)

;; Get contract balance
(define-read-only (get-contract-balance)
  (stx-get-balance (as-contract tx-sender))
)

;; Calculate pending payment for a recipient
(define-read-only (get-pending-payment (recipient principal))
  (let (
    (recipient-data (unwrap! (map-get? recipients recipient) u0))
    (total-received (+ (get-contract-balance) (var-get total-released)))
    (payment (if (is-eq (var-get total-shares) u0)
                u0
                (/ (* total-received (get shares recipient-data)) (var-get total-shares))))
  )
    (if (>= payment (get released recipient-data))
        (- payment (get released recipient-data))
        u0
    )
  )
)

;; Calculate pending token payment for a recipient
(define-read-only (get-pending-token-payment (token principal) (recipient principal))
  (let (
    (recipient-data (default-to {shares: u0, released: u0, active: false} (map-get? recipients recipient)))
    (total-token-received (default-to u0 (map-get? total-token-released token)))
    (token-payment (if (is-eq (var-get total-shares) u0)
                      u0
                      (/ (* total-token-received (get shares recipient-data)) (var-get total-shares))))
    (already-released (default-to u0 (map-get? token-released {token: token, recipient: recipient})))
  )
    (if (>= token-payment already-released)
        (- token-payment already-released)
        u0
    )
  )
)

;; Check if contract is paused
(define-read-only (is-paused)
  (var-get contract-paused)
)

;; Check if token is approved
(define-read-only (is-token-approved (token principal))
  (default-to false (map-get? approved-tokens token))
)

;; Get all recipients (helper function for frontend)
(define-read-only (get-all-recipients)
  (let (
    (count (var-get recipient-count))
  )
    (map get-recipient-by-index (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9))
  )
)

;; Get contract info
(define-read-only (get-contract-info)
  {
    total-shares: (var-get total-shares),
    total-released: (var-get total-released),
    recipient-count: (var-get recipient-count),
    contract-balance: (get-contract-balance),
    is-paused: (var-get contract-paused),
    owner: CONTRACT_OWNER
  }
)

;; Private functions

;; Enhanced recipient validation
(define-private (is-valid-recipient (recipient principal))
  (and 
    (not (is-eq recipient (as-contract tx-sender)))
    (not (is-eq recipient CONTRACT_OWNER))
    (is-standard recipient)
  )
)

;; Validate shares amount
(define-private (is-valid-shares (shares uint))
  (and (> shares u0) (<= shares MAX_SHARES))
)

;; Check recipient limit
(define-private (within-recipient-limit)
  (< (var-get recipient-count) MAX_RECIPIENTS)
)

;; Update recipient in the list
(define-private (add-to-recipient-list (recipient principal))
  (let (
    (current-count (var-get recipient-count))
  )
    (asserts! (within-recipient-limit) ERR_INVALID_RECIPIENT)
    (map-set recipient-list current-count recipient)
    (var-set recipient-count (+ current-count u1))
    (ok true)
  )
)

;; Safe arithmetic operations to prevent overflow
(define-private (safe-add (a uint) (b uint))
  (let ((result (+ a b)))
    (asserts! (>= result a) ERR_INVALID_AMOUNT)
    (ok result)
  )
)

(define-private (safe-sub (a uint) (b uint))
  (if (>= a b)
    (ok (- a b))
    (err ERR_INVALID_AMOUNT)
  )
)

;; Helper function for fold
(define-private (release-payment-fold (index uint) (previous-response (response uint uint)))
  (match previous-response
    success (match (get-recipient-by-index index)
      some-recipient (match (release-payment some-recipient)
        success-amount (ok (+ success success-amount))
        error-code (ok success))
      (ok success))
    error-code (err error-code)
  )
)

;; Public functions

;; Add approved token (owner only)
(define-public (add-approved-token (token principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (is-standard token) ERR_INVALID_TOKEN)
    (map-set approved-tokens token true)
    (ok true)
  )
)

;; Remove approved token (owner only)
(define-public (remove-approved-token (token principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (is-standard token) ERR_INVALID_TOKEN)
    (asserts! (is-some (map-get? approved-tokens token)) ERR_INVALID_TOKEN)
    (map-delete approved-tokens token)
    (ok true)
  )
)

;; Add a new recipient with enhanced validation
(define-public (add-recipient (recipient principal) (shares uint))
  (begin
    ;; Security checks
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-valid-recipient recipient) ERR_INVALID_RECIPIENT)
    (asserts! (is-valid-shares shares) ERR_INVALID_SHARE)
    (asserts! (is-none (map-get? recipients recipient)) ERR_RECIPIENT_EXISTS)
    (asserts! (within-recipient-limit) ERR_INVALID_RECIPIENT)
    
    ;; Safe arithmetic for total shares
    (let ((new-total (unwrap! (safe-add (var-get total-shares) shares) ERR_INVALID_AMOUNT)))
      (map-set recipients recipient {
        shares: shares,
        released: u0,
        active: true
      })
      
      (var-set total-shares new-total)
      (unwrap! (add-to-recipient-list recipient) ERR_INVALID_RECIPIENT)
      (ok true)
    )
  )
)

;; Update recipient shares with enhanced security
(define-public (update-recipient-shares (recipient principal) (new-shares uint))
  (let (
    (recipient-data (unwrap! (map-get? recipients recipient) ERR_RECIPIENT_NOT_FOUND))
    (old-shares (get shares recipient-data))
  )
    ;; Security checks
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-valid-recipient recipient) ERR_INVALID_RECIPIENT)
    (asserts! (is-valid-shares new-shares) ERR_INVALID_SHARE)
    
    ;; Safe arithmetic for total shares update
    (let (
      (reduced-total (unwrap! (safe-sub (var-get total-shares) old-shares) ERR_INVALID_AMOUNT))
      (new-total (unwrap! (safe-add reduced-total new-shares) ERR_INVALID_AMOUNT))
    )
      (var-set total-shares new-total)
      (map-set recipients recipient (merge recipient-data {shares: new-shares}))
      (ok true)
    )
  )
)

;; Remove a recipient with enhanced security
(define-public (remove-recipient (recipient principal))
  (let (
    (recipient-data (unwrap! (map-get? recipients recipient) ERR_RECIPIENT_NOT_FOUND))
  )
    ;; Security checks
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-valid-recipient recipient) ERR_INVALID_RECIPIENT)
    
    ;; Release any pending payments first
    (try! (release-payment recipient))
    
    ;; Safe arithmetic for total shares update
    (let (
      (new-total (unwrap! (safe-sub (var-get total-shares) (get shares recipient-data)) ERR_INVALID_AMOUNT))
    )
      (var-set total-shares new-total)
      (map-delete recipients recipient)
      (ok true)
    )
  )
)

;; Release payment to a specific recipient
(define-public (release-payment (recipient principal))
  (let (
    (recipient-data (unwrap! (map-get? recipients recipient) ERR_RECIPIENT_NOT_FOUND))
    (payment (get-pending-payment recipient))
  )
    ;; Security checks
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-valid-recipient recipient) ERR_INVALID_RECIPIENT)
    (asserts! (get active recipient-data) ERR_RECIPIENT_NOT_FOUND)
    (asserts! (> payment u0) ERR_NO_PAYMENT_DUE)
    (asserts! (>= (get-contract-balance) payment) ERR_INSUFFICIENT_BALANCE)
    
    (try! (as-contract (stx-transfer? payment tx-sender recipient)))
    
    ;; Safe arithmetic for released amount update
    (let (
      (new-released (unwrap! (safe-add (get released recipient-data) payment) ERR_INVALID_AMOUNT))
      (new-total-released (unwrap! (safe-add (var-get total-released) payment) ERR_INVALID_AMOUNT))
    )
      (map-set recipients recipient (merge recipient-data {
        released: new-released
      }))
      
      (var-set total-released new-total-released)
      (ok payment)
    )
  )
)

;; Release token payment with enhanced security
(define-public (release-token-payment (token-contract <ft-trait>) (recipient principal))
  (let (
    (recipient-data (unwrap! (map-get? recipients recipient) ERR_RECIPIENT_NOT_FOUND))
    (token-principal (contract-of token-contract))
  )
    ;; Security checks
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-valid-recipient recipient) ERR_INVALID_RECIPIENT)
    (asserts! (get active recipient-data) ERR_RECIPIENT_NOT_FOUND)
    (asserts! (is-token-approved token-principal) ERR_INVALID_TOKEN)
    
    (let (
      (token-balance (unwrap! (contract-call? token-contract get-balance (as-contract tx-sender)) ERR_INVALID_TOKEN))
      (payment (get-pending-token-payment token-principal recipient))
      (current-released (default-to u0 (map-get? token-released {token: token-principal, recipient: recipient})))
    )
      (asserts! (> payment u0) ERR_NO_PAYMENT_DUE)
      
      (try! (as-contract (contract-call? token-contract transfer payment tx-sender recipient none)))
      
      ;; Safe arithmetic for token release tracking
      (let (
        (new-released (unwrap! (safe-add current-released payment) ERR_INVALID_AMOUNT))
        (new-total-token-released (unwrap! (safe-add (default-to u0 (map-get? total-token-released token-principal)) payment) ERR_INVALID_AMOUNT))
      )
        (map-set token-released {token: token-principal, recipient: recipient} new-released)
        (map-set total-token-released token-principal new-total-token-released)
        
        (ok payment)
      )
    )
  )
)

;; Release payments to all recipients
(define-public (release-all-payments)
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (> (var-get total-shares) u0) ERR_ZERO_TOTAL_SHARES)
    
    (fold release-payment-fold 
      (list u0 u1 u2 u3 u4 u5 u6 u7 u8 u9) 
      (ok u0))
  )
)

;; Pause/unpause contract
(define-public (set-paused (paused bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (var-set contract-paused paused)
    (ok true)
  )
)

;; Emergency withdrawal function (only owner)
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_OWNER_ONLY)
    (asserts! (<= amount (get-contract-balance)) ERR_INSUFFICIENT_BALANCE)
    
    (try! (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER)))
    (ok true)
  )
)

;; Receive payments (payable function)
(define-public (receive-payment)
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (ok true)
  )
)